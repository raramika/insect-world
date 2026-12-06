import Foundation
import Observation
import SwiftUI

enum AppAppearance: String {
    case paper
    case museum

    var colorScheme: ColorScheme { self == .museum ? .dark : .light }
    var title: String { self == .museum ? AppStrings.text("纸感图鉴", "Paper catalog") : AppStrings.text("博物馆之夜", "Museum night") }
    var systemImage: String { self == .museum ? "sun.max" : "moon.stars" }
}

enum AppDestination: String, CaseIterable, Identifiable {
    case explore
    case gallery
    case ask
    case lesson
    case notes

    var id: String { rawValue }

    var title: String {
        switch self {
        case .explore: AppStrings.text("探索", "Explore")
        case .gallery: AppStrings.text("图鉴", "Catalog")
        case .ask: AppStrings.text("问答", "Ask")
        case .lesson: AppStrings.text("讲解", "Learn")
        case .notes: AppStrings.text("笔记", "Notes")
        }
    }

    var systemImage: String {
        switch self {
        case .explore: "viewfinder"
        case .gallery: "square.grid.2x2"
        case .ask: "text.bubble"
        case .lesson: "sparkles"
        case .notes: "book.closed"
        }
    }
}

@MainActor
@Observable
final class AppModel {
    var destination: AppDestination = .explore
    var speciesID = "rhinoceros-beetle"
    var speciesName = AppStrings.text("昆虫世界", "Insect World")
    var language: AppLanguage = .system {
        didSet {
            defaults.set(language.rawValue, forKey: languageKey)
            AppStrings.setLanguage(language)
        }
    }
    private var questionDraft: String?
    private var lessonReviewQuestionID: String?
    var paywall: PremiumPaywall?
    private(set) var lockedSpecimenName: String?
    /// 编辑中的状态（见 EditingState.swift）：不放在页面的 @State 里，折叠/展开重建视图树时也不丢
    var sightingEdit: SightingEditSession?
    var fieldKey: FieldKey?
    var isShowingJournal = false
    var catalogFilter = CatalogFilter()
    var appearance: AppAppearance = .paper {
        didSet { defaults.set(appearance.rawValue, forKey: appearanceKey) }
    }
    private let defaults: UserDefaults
    private let savedSpeciesKey = "lastSpeciesID"
    private let appearanceKey = "appearance"
    private let languageKey = "interfaceLanguage"
    let fieldNotes: MetalFieldNotesStore
    let questionHistory: InsectQuestionHistoryStore
    let learningProgress: InsectLearningProgressStore
    let favorites: InsectFavoritesStore
    let fieldPhotos: InsectFieldPhotoStore
    let dailyObservations: InsectDailyObservationStore
    let purchases: PurchaseStore
    let onlineAIConsent: OnlineAIConsentStore
    let aiTrial: AITrialStore
    let sightings: InsectSightingStore
    let reviewPrompt: ReviewPromptService
    /// Goes up each time a saved sighting earns a rating prompt; AppView asks iOS for it.
    private(set) var reviewRequestCount = 0

    init(
        defaults: UserDefaults = .standard,
        purchases: PurchaseStore = PurchaseStore(),
        aiTrial: AITrialStore? = nil,
        reviewPrompt: ReviewPromptService? = nil
    ) {
        self.defaults = defaults
        self.reviewPrompt = reviewPrompt ?? ReviewPromptService(defaults: defaults)
        self.purchases = purchases
        fieldNotes = MetalFieldNotesStore(defaults: defaults)
        questionHistory = InsectQuestionHistoryStore(defaults: defaults)
        learningProgress = InsectLearningProgressStore(defaults: defaults)
        favorites = InsectFavoritesStore(defaults: defaults)
        fieldPhotos = InsectFieldPhotoStore(defaults: defaults)
        sightings = InsectSightingStore(defaults: defaults)
        dailyObservations = InsectDailyObservationStore(defaults: defaults)
        onlineAIConsent = OnlineAIConsentStore(defaults: defaults)
        self.aiTrial = aiTrial ?? AITrialStore(defaults: defaults)
        appearance = AppAppearance(rawValue: defaults.string(forKey: appearanceKey) ?? "") ?? .paper
        language = AppLanguage(rawValue: defaults.string(forKey: languageKey) ?? "") ?? .system
        AppStrings.setLanguage(language)
        if let id = defaults.string(forKey: savedSpeciesKey),
           let insect = MetalInsectCatalog.load().insects.first(where: { $0.id == id }) {
            speciesID = insect.id
            speciesName = insect.name
        }
        purchases.onEntitlementsChanged = { [weak self] in self?.enforceEntitlements() }
    }

    func navigate(to destination: AppDestination) {
        self.destination = destination
    }

    func surprise() {
        destination = .explore
        let allInsects = MetalInsectCatalog.load().insects
        let insects = purchases.isCatalogUnlocked
            ? allInsects
            : allInsects.filter { purchases.canOpen(speciesID: $0.id) }
        guard let current = insects.firstIndex(where: { $0.id == speciesID }), !insects.isEmpty else { return }
        let next = insects[(current * 5 + 3) % insects.count]
        updateSpecies(id: next.id, name: next.name)
    }

    func toggleAppearance() {
        appearance = appearance == .paper ? .museum : .paper
    }

    /// 退款或购买被撤销后，上次停留的付费标本不能继续开着：观察台、讲解都直接读 speciesID，
    /// 绕过了 selectSpecies 的权限检查。读完购买记录后若当前标本已无权打开，换回今天的免费标本。
    func enforceEntitlements() {
        guard purchases.hasLoadedEntitlements || purchases.isCatalogUnlocked else {
            // 第一次读完之前 isCatalogUnlocked 还是默认的 false，不能据此把已购用户赶走
            return
        }
        guard !purchases.canOpen(speciesID: speciesID) else { return }
        let freeID = PremiumCatalogPolicy.dailyStarterSpeciesID()
        guard let free = MetalInsectCatalog.load().insects.first(where: { $0.id == freeID }) else { return }
        updateSpecies(id: free.id, name: free.name)
    }

    func updateSpecies(id: String, name: String) {
        speciesID = id
        speciesName = name
        defaults.set(id, forKey: savedSpeciesKey)
    }

    /// Saving a new field sighting is the positive moment that may lead to a rating prompt.
    func recordSavedSighting(isNew: Bool) {
        guard isNew, reviewPrompt.recordPositiveMoment() else { return }
        reviewRequestCount += 1
    }

    func completeDailyObservation(id: String, name: String) {
        dailyObservations.complete(speciesID: id)
        updateSpecies(id: id, name: name)
        destination = .explore
    }

    @discardableResult
    func selectSpecies(id: String, name: String) -> Bool {
        guard purchases.canOpen(speciesID: id) else {
            showPaywall(.catalog, lockedSpecimenName: name)
            return false
        }
        updateSpecies(id: id, name: name)
        return true
    }

    func showPaywall(_ target: PremiumPaywall, lockedSpecimenName: String? = nil) {
        guard target != .ai || InsectWorldReleaseFeatures.aiSubscriptionsEnabled else { return }
        self.lockedSpecimenName = target == .catalog ? lockedSpecimenName : nil
        paywall = target
    }

    func askAboutCurrentSpecies() {
        questionDraft = AppStrings.text(
            "\(speciesName)有什么值得观察的特点？",
            "What is worth observing about \(speciesName)?"
        )
        destination = .ask
    }

    func askForQuizReview(_ quizQuestion: String) {
        questionDraft = AppStrings.text(
            "\(speciesName)：\(quizQuestion) 请结合资料讲解这道题的关键。",
            "\(speciesName): \(quizQuestion) Please explain the key point using the catalog."
        )
        destination = .ask
    }

    /// 问答没有命中随包资料时，保留原问题交给图鉴检索，而不假装生成了答案。
    /// 只换搜索词，清掉别的筛选：否则「只看收藏」之类会把要找的那只虫藏起来。
    func searchCatalog(for query: String) {
        catalogFilter = CatalogFilter(query: query.trimmingCharacters(in: .whitespacesAndNewlines))
        destination = .gallery
    }

    /// 从学习足迹返回时，把用户带到具体错题，而不是只回到该物种的讲解首页。
    func reviewQuiz(speciesID: String, speciesName: String, questionID: String) {
        updateSpecies(id: speciesID, name: speciesName)
        lessonReviewQuestionID = questionID
        destination = .lesson
    }

    /// 接收原生 `insect-world://s/<id>` 及公开站点的 `/s/<id>/` 链接。
    /// 只接受已收录物种与固定公开域名，避免外部链接改变应用到未知状态。
    @discardableResult
    func openDeepLink(_ url: URL) -> Bool {
        guard let id = Self.speciesID(from: url),
              let species = MetalInsectCatalog.load().insects.first(where: { $0.id == id }) else {
            return false
        }
        // 冷启动时深链接可能比购买记录先到：付费标本此刻 canOpen 还是 false，
        // 直接判定会给已购用户弹付费墙。先等购买记录读完再决定。
        if !purchases.canOpen(speciesID: species.id) && !purchases.hasLoadedEntitlements {
            Task { [weak self] in
                guard let self else { return }
                await self.purchases.waitForEntitlements()
                if self.selectSpecies(id: species.id, name: species.name) { self.destination = .explore }
            }
            return true
        }
        guard selectSpecies(id: species.id, name: species.name) else { return true }
        destination = .explore
        return true
    }

    func takeQuestionDraft() -> String? {
        defer { questionDraft = nil }
        return questionDraft
    }

    func takeLessonReviewQuestionID(for speciesID: String) -> String? {
        guard lessonReviewQuestionID != nil, self.speciesID == speciesID else { return nil }
        defer { lessonReviewQuestionID = nil }
        return lessonReviewQuestionID
    }

    var publicShareURL: URL {
        URL(string: "https://insect-world.xinghebit.com/s/\(speciesID)/")!
    }

    private static func speciesID(from url: URL) -> String? {
        let segments = url.pathComponents.filter { $0 != "/" }
        switch url.scheme?.lowercased() {
        case "insect-world":
            let nativeSegments = [url.host].compactMap { $0 } + segments
            guard nativeSegments.count == 2,
                  ["s", "specimen"].contains(nativeSegments[0].lowercased()) else { return nil }
            return nativeSegments[1]
        case "https":
            let trustedHosts = ["insect-world.xinghebit.com", "insect-world.pages.dev"]
            guard let host = url.host?.lowercased(), trustedHosts.contains(host) else { return nil }
            if segments.count == 2, segments[0] == "s" { return segments[1] }
            if segments.count == 3, segments[0] == "en", segments[1] == "s" { return segments[2] }
            return URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first(where: { $0.name == "s" })?
                .value
        default:
            return nil
        }
    }

}
