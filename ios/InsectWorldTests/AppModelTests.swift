import XCTest
import StoreKit
import StoreKitTest
@testable import InsectWorld

@MainActor
final class AppModelTests: XCTestCase {
    func testLifetimeTransactionUnlocksExpansionAfterRestore() async throws {
        let config = try XCTUnwrap(Bundle(for: AppModel.self).url(forResource: "InsectWorld", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: config)
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions() }
        let ids = ["mayfly", "silverfish", "western-flower-thrips"]
        let initial = PurchaseStore()
        await initial.refreshEntitlements()
        XCTAssertTrue(ids.allSatisfy { !initial.canOpen(speciesID: $0) })
        try await buyOrSkip(session, InsectWorldProductID.catalogLifetime)
        // StoreKitTest can report the transaction before it reaches currentEntitlements.
        for _ in 0..<40 {
            await initial.refreshEntitlements()
            if initial.isCatalogUnlocked { break }
            try await Task.sleep(for: .milliseconds(250))
        }
        guard ids.allSatisfy({ initial.canOpen(speciesID: $0) }) else {
            return XCTFail("StoreKit did not deliver the lifetime entitlement within 10 seconds")
        }

        let reopened = PurchaseStore()
        await reopened.restore()
        XCTAssertNil(reopened.purchaseError)
        XCTAssertTrue(reopened.isCatalogUnlocked)
        XCTAssertTrue(ids.allSatisfy { reopened.canOpen(speciesID: $0) })
        XCTAssertEqual(PremiumCatalogPolicy.starterSpecies.count, 30)
    }

    /// Recent simulators make SKTestSession.buyProduct throw StoreKitError.notEntitled
    /// before any app code runs (Apple Developer Forums thread 836842). Skip rather than
    /// fail on that framework error; any other error still fails the test.
    private func buyOrSkip(_ session: SKTestSession, _ productID: String) async throws {
        do {
            _ = try await session.buyProduct(identifier: productID)
        } catch let error as StoreKitError {
            guard case .notEntitled = error else { throw error }
            throw XCTSkip("StoreKitTest cannot simulate purchases on this simulator (StoreKitError.notEntitled)")
        }
    }

    func testUnsupportedSystemLanguagesFallBackToEnglish() {
        XCTAssertEqual(AppLanguage.resolve(preferredLanguages: []), .en)
        XCTAssertEqual(AppLanguage.resolve(preferredLanguages: ["sv-SE", "ru-RU"]), .en)
        XCTAssertEqual(AppLanguage.resolve(preferredLanguages: ["en-GB", "zh-Hans"]), .en)
        XCTAssertEqual(AppLanguage.resolve(preferredLanguages: ["sv-SE", "fr-CA"]), .fr)
        XCTAssertEqual(AppLanguage.resolve(preferredLanguages: ["de-CH"]), .de)
        XCTAssertEqual(AppLanguage.resolve(preferredLanguages: ["zh_Hant_MO"]), .zhHant)
    }

    func testFrenchAndGermanSelectTheirCatalogsAndUseEnglishForMissingInterfaceText() {
        let original = AppStrings.language
        defer { AppStrings.setLanguage(original) }
        let cases: [(AppLanguage, MetalInsectCatalog.Language)] = [(.fr, .fr), (.de, .de)]
        for (language, catalogLanguage) in cases {
            AppStrings.setLanguage(language)
            XCTAssertEqual(AppStrings.text("未收录的测试文案", "English fallback"), "English fallback")
            XCTAssertEqual(MetalInsectCatalog.Language.preferred, catalogLanguage)
            XCTAssertFalse(language.isRightToLeft)
        }
    }

    func testFrenchAndGermanInterfacePacksResolveNavigationAndNestedCounts() {
        XCTAssertEqual(AppStrings.text("探索", "Explore", language: .fr), "Explorer")
        XCTAssertEqual(AppStrings.text("图鉴", "Catalog", language: .de), "Katalog")
        XCTAssertEqual(
            AppStrings.text("观察照片（3）", "Observation photos (3)", language: .fr),
            "Photos d’observation (3)"
        )
        XCTAssertEqual(
            AppStrings.text("本页测验：已掌握 2 / 5", "Quiz: 2 / 5", language: .de),
            "Quiz dieser Seite: 2 / 5 beherrscht"
        )
    }

    func testTranslatedStarterPromptsRetainEnglishCatalogIntentAndDisplayedQuestion() throws {
        let catalog = MetalInsectCatalog.load(language: .en, bundle: Bundle(for: AppModel.self))
        let answerer = InsectQuestionAnswerer(catalog: catalog)
        let prompts = [
            ("帝王蝶迁徙到哪里？", "Where does the monarch butterfly migrate?", "monarch-butterfly"),
            ("大蚊会叮人吸血吗？", "Do crane flies bite or drink blood?", "crane-fly"),
            ("熊蜂为什么会声波授粉？", "Why do bumblebees buzz-pollinate?", "bumblebee"),
            ("怎么认出德国小蠊？", "How can I identify a German cockroach?", "cockroach")
        ]
        for language in [AppLanguage.fr, .de] {
            for (zh, english, speciesID) in prompts {
                let question = AppStrings.text(zh, english, language: language)
                let answer = try XCTUnwrap(answerer.answer(to: question))
                XCTAssertEqual(answer.species.id, speciesID)
                XCTAssertEqual(answer.question, question)
                XCTAssertFalse(answer.text.isEmpty)
                if speciesID == "monarch-butterfly" {
                    XCTAssertTrue(answer.text.contains("Mexico"))
                    XCTAssertEqual(answer.sources, ["Range", "Habitat and ecology"])
                }
            }
        }
    }

    func testShareURLUsesCurrentSpecies() {
        let model = AppModel()
        model.speciesID = "ladybird"
        XCTAssertEqual(model.publicShareURL.absoluteString, "https://insect-world.xinghebit.com/s/ladybird/")
    }

    func testAllDestinationsHaveUniqueIdentity() {
        XCTAssertEqual(Set(AppDestination.allCases.map(\.id)).count, AppDestination.allCases.count)
    }

    func testPremiumProductIdentifiersAreUniqueAndUseTheAppBundlePrefix() {
        let expectedCount = InsectWorldReleaseFeatures.aiSubscriptionsEnabled ? 3 : 1
        XCTAssertEqual(InsectWorldProductID.all.count, expectedCount)
        XCTAssertTrue(InsectWorldProductID.all.allSatisfy { $0.hasPrefix("com.xinghebit.insectworld.") })
        if !InsectWorldReleaseFeatures.aiSubscriptionsEnabled {
            XCTAssertEqual(InsectWorldProductID.all, InsectWorldProductID.catalogProducts)
        }
    }

    func testOnlineAIConsentCanBeGrantedAndWithdrawn() {
        let suite = "OnlineAIConsentTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let consent = OnlineAIConsentStore(defaults: defaults)

        XCTAssertFalse(consent.hasConsented)
        consent.grant()
        XCTAssertTrue(OnlineAIConsentStore(defaults: defaults).hasConsented)
        consent.withdraw()
        XCTAssertFalse(OnlineAIConsentStore(defaults: defaults).hasConsented)
    }

    func testAITrialStartsWithAllowanceAndPersistsServerCount() {
        let suite = "AITrialTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        var idLoads = 0
        let trial = AITrialStore(defaults: defaults) {
            idLoads += 1
            return "6f1c2a7e-3b4d-4e5f-8a9b-0c1d2e3f4a5b"
        }

        XCTAssertEqual(trial.remaining, AITrialStore.allowance)
        XCTAssertEqual(trial.isAvailable, InsectWorldReleaseFeatures.aiSubscriptionsEnabled)
        XCTAssertEqual(trial.installID, trial.installID)
        XCTAssertEqual(idLoads, 1, "The install ID is read once and cached")

        trial.record(remaining: 2)
        XCTAssertEqual(AITrialStore(defaults: defaults).remaining, 2)
        trial.markExhausted()
        let reloaded = AITrialStore(defaults: defaults)
        XCTAssertEqual(reloaded.remaining, 0)
        XCTAssertFalse(reloaded.isAvailable)
    }

    func testStarterCollectionSpansThePrimarySpecimenTypes() {
        let catalog = MetalInsectCatalog.load(language: .zh, bundle: Bundle(for: AppModel.self))
        let free = catalog.insects.filter { !PremiumCatalogPolicy.requiresCatalogUnlock(speciesID: $0.id) }
        XCTAssertEqual(free.count, 30)
        XCTAssertEqual(PremiumCatalogPolicy.starterRotation.count, 30)
        XCTAssertEqual(Set(free.map(\.order)).count, 14)
        XCTAssertFalse(PremiumCatalogPolicy.requiresCatalogUnlock(speciesID: "rhinoceros-beetle"))
        XCTAssertFalse(PremiumCatalogPolicy.requiresCatalogUnlock(speciesID: "monarch-butterfly"))
        XCTAssertFalse(PremiumCatalogPolicy.requiresCatalogUnlock(speciesID: "dragonfly"))
        XCTAssertTrue(PremiumCatalogPolicy.requiresCatalogUnlock(speciesID: "stag-beetle"))
    }

    func testDailyObservationAlwaysUsesADeterministicFreeStarterSpecimen() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = Date(timeIntervalSince1970: 1_704_067_200) // 2024-01-01 UTC

        let first = PremiumCatalogPolicy.dailyStarterSpeciesID(for: date, calendar: calendar)
        let second = PremiumCatalogPolicy.dailyStarterSpeciesID(for: date, calendar: calendar)

        XCTAssertEqual(first, second)
        XCTAssertTrue(PremiumCatalogPolicy.starterSpecies.contains(first))
        XCTAssertFalse(PremiumCatalogPolicy.requiresCatalogUnlock(speciesID: first))
    }

    func testLockedSpeciesOpensCatalogPaywallWithoutChangingSelection() {
        let suite = "AppModelPurchaseTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)

        XCTAssertFalse(model.selectSpecies(id: "stag-beetle", name: "中华大锹甲"))
        XCTAssertEqual(model.paywall, .catalog)
        XCTAssertEqual(model.speciesID, "rhinoceros-beetle")

        XCTAssertTrue(model.selectSpecies(id: "monarch-butterfly", name: "帝王蝶"))
        XCTAssertEqual(model.speciesID, "monarch-butterfly")
    }

    func testCurrentSpeciesIsPersisted() {
        let suite = "AppModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)

        model.updateSpecies(id: "ladybird", name: "七星瓢虫")

        XCTAssertEqual(defaults.string(forKey: "lastSpeciesID"), "ladybird")
        XCTAssertEqual(model.speciesName, "七星瓢虫")
    }

    func testAppearanceIsPersisted() {
        let suite = "AppModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)

        model.toggleAppearance()

        XCTAssertEqual(model.appearance, .museum)
        XCTAssertEqual(AppModel(defaults: defaults).appearance, .museum)
    }

    func testInterfaceLanguagePersistsAndSelectsTheExpectedCatalog() {
        let originalLanguage = AppStrings.language
        defer { AppStrings.setLanguage(originalLanguage) }
        let suite = "AppModelLanguageTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)

        model.language = .ja

        XCTAssertEqual(defaults.string(forKey: "interfaceLanguage"), AppLanguage.ja.rawValue)
        XCTAssertEqual(AppModel(defaults: defaults).language, .ja)
        XCTAssertFalse(AppLanguage.ja.usesChineseCatalog)
        XCTAssertTrue(AppLanguage.zhHant.usesChineseCatalog)
    }

    func testCuratedInterfaceLanguagePacksAndTraditionalConversion() {
        let original = AppStrings.language
        defer { AppStrings.setLanguage(original) }

        AppStrings.setLanguage(.ja)
        XCTAssertEqual(AppStrings.text("探索", "Explore"), "観察")

        AppStrings.setLanguage(.ko)
        XCTAssertEqual(AppStrings.text("图鉴", "Catalog"), "도감")

        AppStrings.setLanguage(.es)
        XCTAssertEqual(AppStrings.text("问答", "Ask"), "Preguntar")

        AppStrings.setLanguage(.ar)
        XCTAssertEqual(AppStrings.text("图鉴", "Catalog"), "الكتالوج")
        XCTAssertTrue(AppLanguage.ar.isRightToLeft)

        AppStrings.setLanguage(.zhHant)
        XCTAssertEqual(AppStrings.text("图鉴", "Catalog"), "圖鑑")
    }

    /// 语言包里带插值的键（如「版本 \\(version) · …」）要在运行时匹配已经代入数值的字符串。
    func testInterpolatedStringsResolveInLanguagePacks() {
        let original = AppStrings.language
        defer { AppStrings.setLanguage(original) }

        AppStrings.setLanguage(.ja)
        let version = "1.0.0"
        XCTAssertEqual(
            AppStrings.text("版本 \(version) · 63 种昆虫 · 14 个目", "Version \(version) · 63 insects · 14 orders"),
            "バージョン 1.0.0 · 63種の昆虫 · 14目"
        )
    }

    /// 宽泛模板（如 "\\(n) 种"）也能匹配更长的句子，必须选最具体的模板，否则中文前半截会留在译文里。
    func testInterpolationPrefersTheMostSpecificTemplate() {
        let original = AppStrings.language
        defer { AppStrings.setLanguage(original) }
        let seen = 0, total = 63

        AppStrings.setLanguage(.ja)
        XCTAssertEqual(AppStrings.text("已在野外见过 \(seen) / \(total) 种", "Seen in the field: \(seen) of \(total)"), "野外で見た種：0 / 63")
        AppStrings.setLanguage(.es)
        XCTAssertEqual(AppStrings.text("已在野外见过 \(seen) / \(total) 种", "Seen in the field: \(seen) of \(total)"), "Vistos en el campo: 0 de 63")
        XCTAssertGreaterThan(AppStrings.literalCharacterCount("已在野外见过 \\(a) / \\(b) 种"), AppStrings.literalCharacterCount("\\(n) 种"))
    }

    func testEnglishRangeAnswerSeparatesSentences() throws {
        let original = AppStrings.language
        defer { AppStrings.setLanguage(original) }
        AppStrings.setLanguage(.en)
        let catalog = MetalInsectCatalog.load(bundle: Bundle(for: AppModel.self))
        let answer = try XCTUnwrap(InsectQuestionAnswerer(catalog: catalog).answer(to: "Where does the monarch butterfly live?"))
        XCTAssertNil(answer.text.range(of: #"[a-z]\.[A-Z]"#, options: .regularExpression), answer.text)
    }

    func testQuestionAnswererCitesBundledMonarchMigrationFacts() {
        let catalog = MetalInsectCatalog.load(bundle: Bundle(for: AppModel.self))
        let answer = InsectQuestionAnswerer(catalog: catalog).answer(to: "帝王蝶迁徙到哪里？")

        XCTAssertEqual(answer?.species.id, "monarch-butterfly")
        XCTAssertTrue(answer?.text.contains("墨西哥") == true)
        XCTAssertTrue(answer?.sources.contains("分布范围") == true)
    }

    func testQuestionAnswererUsesQuizExplanationForReviewQuestion() {
        let catalog = MetalInsectCatalog.load(bundle: Bundle(for: AppModel.self))
        let answer = InsectQuestionAnswerer(catalog: catalog).answer(
            to: "帝王蝶：帝王蝶翅膀鲜艳的橙黑配色，最主要的作用是什么？ 请结合资料讲解这道题的关键。"
        )

        XCTAssertTrue(answer?.text.contains("这题的关键") == true)
        XCTAssertEqual(answer?.sources, ["快速测验"])
    }

    func testQuestionAnswererCanUseAnExplicitSpecimenForAContextualQuestion() {
        let catalog = MetalInsectCatalog.load(bundle: Bundle(for: AppModel.self))
        let monarch = try! XCTUnwrap(catalog.insects.first(where: { $0.id == "monarch-butterfly" }))

        let answer = InsectQuestionAnswerer(catalog: catalog).answer(to: "它生活在哪里？", for: monarch)

        XCTAssertEqual(answer?.species.id, "monarch-butterfly")
        XCTAssertTrue(answer?.text.contains("墨西哥") == true)
        XCTAssertEqual(answer?.sources, ["分布范围", "栖境与生态"])
    }

    func testEnglishCatalogAndQuestionAnswererUseBundledEnglishEvidence() {
        let catalog = MetalInsectCatalog.load(language: .en, bundle: Bundle(for: AppModel.self))
        let answer = InsectQuestionAnswerer(catalog: catalog).answer(to: "Where does the monarch butterfly migrate?")

        XCTAssertEqual(catalog.language, .en)
        XCTAssertEqual(catalog.insects.count, 93)
        XCTAssertEqual(catalog.insects.first(where: { $0.id == "monarch-butterfly" })?.name, "Monarch Butterfly")
        XCTAssertEqual(answer?.species.id, "monarch-butterfly")
        XCTAssertTrue(answer?.text.contains("Mexico") == true)
        XCTAssertEqual(answer?.sources, ["Range", "Habitat and ecology"])
    }

    func testTaxonomicOrderPresentationFollowsCatalogLanguage() {
        XCTAssertEqual(MetalInsectPresentation.orderName(for: "coleoptera", language: .zh), "鞘翅目")
        XCTAssertEqual(MetalInsectPresentation.orderName(for: "coleoptera", language: .en), "Coleoptera")
    }

    func testCurrentSpecimenCanSeedAnAskDraft() {
        let suite = "AppModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)
        model.updateSpecies(id: "monarch-butterfly", name: "帝王蝶")

        model.askAboutCurrentSpecies()

        XCTAssertEqual(model.destination, .ask)
        XCTAssertEqual(model.takeQuestionDraft(), "帝王蝶有什么值得观察的特点？")
        XCTAssertNil(model.takeQuestionDraft())
    }

    func testCustomSchemeDeepLinkOpensKnownSpecimen() {
        let suite = "AppModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)

        XCTAssertTrue(model.openDeepLink(URL(string: "insect-world://s/ladybird")!))
        XCTAssertEqual(model.speciesID, "ladybird")
        XCTAssertEqual(model.speciesName, "七星瓢虫")
        XCTAssertEqual(model.destination, .explore)
    }

    func testPublicWebsiteDeepLinksRecognizeEnglishAndLegacyForms() {
        let suite = "AppModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)

        XCTAssertTrue(model.openDeepLink(URL(string: "https://insect-world.xinghebit.com/en/s/monarch-butterfly/")!))
        XCTAssertEqual(model.speciesID, "monarch-butterfly")
        // Keep previously shared Cloudflare URLs working after the production-domain migration.
        XCTAssertTrue(model.openDeepLink(URL(string: "https://insect-world.pages.dev/?s=ladybird")!))
        XCTAssertEqual(model.speciesID, "ladybird")
    }

    /// 冷启动时深链接比购买记录先到：不能凭默认的「未解锁」立刻给已购用户弹付费墙。
    func testLockedDeepLinkWaitsForEntitlementsBeforeShowingPaywall() async {
        let suite = "AppModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)
        XCTAssertFalse(model.purchases.hasLoadedEntitlements)

        XCTAssertTrue(model.openDeepLink(URL(string: "insect-world://s/stag-beetle")!))
        XCTAssertNil(model.paywall, "entitlements not loaded yet: no paywall")
        XCTAssertEqual(model.speciesID, "rhinoceros-beetle")

        // 读完购买记录后（测试环境里没有任何购买）才按真实状态处理：弹付费墙
        await model.purchases.refreshEntitlements()
        await Task.yield()
        for _ in 0..<20 where model.paywall == nil { try? await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(model.paywall, .catalog)
        XCTAssertEqual(model.speciesID, "rhinoceros-beetle")
    }

    func testDeepLinkRejectsUnknownSpeciesAndUntrustedHosts() {
        let suite = "AppModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)

        XCTAssertFalse(model.openDeepLink(URL(string: "insect-world://s/not-a-species")!))
        XCTAssertFalse(model.openDeepLink(URL(string: "https://example.com/s/ladybird/")!))
        XCTAssertEqual(model.speciesID, "rhinoceros-beetle")
    }

    func testWrongQuizCanSeedAnExplanationQuestion() {
        let suite = "AppModelTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)
        model.updateSpecies(id: "monarch-butterfly", name: "帝王蝶")

        model.askForQuizReview("帝王蝶翅膀鲜艳的橙黑配色，最主要的作用是什么？")

        XCTAssertEqual(model.destination, .ask)
        XCTAssertTrue(model.takeQuestionDraft()?.contains("请结合资料讲解") == true)
    }

    func testReviewQuizRoutesToTheSpecificQuestionOnce() {
        let suite = "AppModelReviewQuizTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)

        model.reviewQuiz(speciesID: "monarch-butterfly", speciesName: "帝王蝶", questionID: "warning")

        XCTAssertEqual(model.destination, .lesson)
        XCTAssertEqual(model.speciesID, "monarch-butterfly")
        XCTAssertEqual(model.takeLessonReviewQuestionID(for: "monarch-butterfly"), "warning")
        XCTAssertNil(model.takeLessonReviewQuestionID(for: "monarch-butterfly"))
    }

    func testUnansweredQuestionMovesToTheCatalogSearchAndClearsOtherFilters() {
        let suite = "AppModelCatalogSearchTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)
        model.catalogFilter.favoritesOnly = true
        model.catalogFilter.order = "coleoptera"

        model.searchCatalog(for: "  unknown beetle  ")

        XCTAssertEqual(model.destination, .gallery)
        XCTAssertEqual(model.catalogFilter, CatalogFilter(query: "unknown beetle"))
        XCTAssertTrue(model.catalogFilter.isFiltering)
    }
}
