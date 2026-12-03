import PhotosUI
import SwiftUI
import UIKit

/// 原生图鉴：所有可选物种都来自与 Metal 网格一同导出的 catalog，而非 Web 数据副本。
struct MetalGalleryScreen: View {
    @Bindable var model: AppModel
    let onAbout: () -> Void
    private let catalog = MetalInsectCatalog.load()
    // 搜索词、筛选、正在开的收集册与检索表都在 AppModel 里：Duo 折叠/展开重建这一页时不丢
    private var filter: CatalogFilter { model.catalogFilter }
    private var query: String { filter.trimmedQuery }
    private var orderFilter: String? { filter.order }

    private var english: Bool { catalog.language == .en }
    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en) }

    private var collection: ObservationCollection {
        ObservationCollection(sightings: model.sightings.sightings, species: catalog.insects.map { ($0.id, $0.order) })
    }

    private var orderOptions: [String] {
        catalog.insects.map(\.order).reduce(into: []) { orders, order in
            if !orders.contains(order) { orders.append(order) }
        }
    }

    private var visibleSpecies: [MetalInsectCatalog.Species] {
        catalog.insects.filter { species in
            guard orderFilter == nil || species.order == orderFilter else { return false }
            // 写过笔记或记过观察都算「有笔记」
            guard !filter.notedOnly || model.fieldNotes.contains(species.id) || model.sightings.speciesIDs.contains(species.id) else { return false }
            guard !filter.favoritesOnly || model.favorites.contains(species.id) else { return false }
            guard !query.isEmpty else { return true }
            return species.name.localizedStandardContains(query)
                || species.latin.localizedCaseInsensitiveContains(query)
                || matchesPinyin(species.pinyin, query: query)
        }
    }

    private var dailySpecies: MetalInsectCatalog.Species? {
        guard !filter.isFiltering else { return nil }
        let id = PremiumCatalogPolicy.dailyStarterSpeciesID()
        return catalog.insects.first(where: { $0.id == id })
    }

    var body: some View {
        ScrollView {
            // 外屏这类窄屏上系统会把搜索框收成一个按钮，搜索词就看不见了——尤其是从问答带着
            // 关键词跳过来时，列表已被过滤却不知为何。这里始终把它摆出来，并能一键清除。
            if !query.isEmpty {
                HStack(spacing: 8) {
                    Label(copy("搜索：\(query)", "Search: \(query)"), systemImage: "magnifyingglass")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.ink)
                        .lineLimit(1)
                        .accessibilityIdentifier("gallery-active-search")
                    Spacer(minLength: 8)
                    Button(copy("清除搜索", "Clear search")) { model.catalogFilter.query = "" }
                        .font(.subheadline)
                        .accessibilityIdentifier("gallery-clear-search")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(AppTheme.bronze.opacity(0.12), in: Capsule())
                .padding(.horizontal)
                .padding(.top, 8)
            }
            if let dailySpecies {
                DailyObservationCard(
                    species: dailySpecies,
                    language: model.language,
                    isComplete: model.dailyObservations.isComplete(),
                    streak: model.dailyObservations.currentStreak()
                ) {
                    model.completeDailyObservation(id: dailySpecies.id, name: dailySpecies.name)
                }
                .padding(.horizontal)
                .padding(.top, 8)
            }
            if !filter.isFiltering {
                CollectionCard(collection: collection, language: catalog.language, interfaceLanguage: model.language) { model.isShowingJournal = true }
                    .padding(.horizontal)
                    .padding(.top, 8)
                Button { model.openFieldKey() } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "questionmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(AppTheme.bronze)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(copy("这是什么虫？", "What insect is this?"))
                                .font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink)
                            Text(copy("根据翅形、体型和触角等特征缩小范围", "Narrow down candidates by wing shape, size, and antennae"))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    .padding(16)
                    .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityIdentifier("open-field-key")
                .padding(.horizontal)
            }
            if let orderFilter {
                HStack {
                    Label(MetalInsectPresentation.orderName(for: orderFilter, language: catalog.language), systemImage: "line.3.horizontal.decrease.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.bronze)
                    Spacer()
                    Button(copy("清除", "Clear")) { model.catalogFilter.order = nil }.font(.subheadline)
                }
                .padding(.horizontal)
                .padding(.top, 4)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 164, maximum: 250), spacing: 14)], spacing: 14) {
                ForEach(visibleSpecies) { species in
                    let locked = !model.purchases.canOpen(speciesID: species.id)
                    Button {
                        if model.selectSpecies(id: species.id, name: species.name) {
                            model.navigate(to: .explore)
                        }
                    } label: {
                        SpeciesTile(
                            species: species,
                            language: model.language,
                            isLocked: locked,
                            isCollected: model.sightings.speciesIDs.contains(species.id)
                        )
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityIdentifier("species-\(species.id)")
                    .accessibilityHint(copy("在 Metal 观察台打开", "Open in the Metal observation desk"))
                }
            }
            .padding()
        }
        .background(AppTheme.paper)
        .sheet(isPresented: $model.isShowingJournal) {
            ObservationJournalScreen(model: model, catalog: catalog)
        }
        .sheet(isPresented: Binding(get: { model.fieldKey != nil }, set: { if !$0 { model.closeFieldKey() } })) {
            FieldKeyScreen(model: model, catalog: catalog)
        }
        .navigationTitle(copy("图鉴", "Catalog"))
        .accessibilityIdentifier("screen-gallery")
        .searchable(text: $model.catalogFilter.query, prompt: copy("搜索中文名、学名或拼音", "Search common or scientific name"))
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { Button(action: onAbout) { Label(copy("关于", "About"), systemImage: "info.circle") } }
            ToolbarItem(placement: .topBarTrailing) {
                AppearanceToggle(model: model)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        model.catalogFilter.order = nil
                    } label: {
                        Label(copy("全部 \(catalog.insects.count) 种", "All \(catalog.insects.count) species"), systemImage: orderFilter == nil ? "checkmark" : "circle")
                    }
                    Divider()
                    ForEach(orderOptions, id: \.self) { order in
                        Button {
                            model.catalogFilter.order = order
                        } label: {
                            Label(MetalInsectPresentation.orderName(for: order, language: catalog.language), systemImage: orderFilter == order ? "checkmark" : "circle")
                        }
                    }
                } label: {
                    Label(copy("按目筛选", "Filter by order"), systemImage: "line.3.horizontal.decrease.circle")
                }
                .accessibilityIdentifier("gallery-order-filter")
                .accessibilityValue(orderFilter.map { MetalInsectPresentation.orderName(for: $0, language: catalog.language) } ?? copy("全部", "All"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { model.catalogFilter.notedOnly.toggle() } label: {
                    Label(copy("仅看有笔记的标本", "Only specimens with notes"), systemImage: filter.notedOnly ? "bookmark.fill" : "bookmark")
                }
                .tint(filter.notedOnly ? AppTheme.bronze : nil)
                .accessibilityValue(filter.notedOnly ? copy("已启用", "On") : copy("未启用", "Off"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { model.catalogFilter.favoritesOnly.toggle() } label: {
                    Label(copy("仅看收藏标本", "Only favorites"), systemImage: filter.favoritesOnly ? "star.fill" : "star")
                }
                .tint(filter.favoritesOnly ? AppTheme.bronze : nil)
                .accessibilityIdentifier("gallery-favorites-filter")
                .accessibilityValue(filter.favoritesOnly ? copy("已启用", "On") : copy("未启用", "Off"))
            }
        }
        .overlay {
            if visibleSpecies.isEmpty {
                ContentUnavailableView(
                    query.isEmpty ? copy("没有匹配的标本", "No matching specimens") : copy("未找到 \(query)", "No results for \(query)"),
                    systemImage: "magnifyingglass",
                    description: Text(copy("可调整分类、收藏、笔记或搜索条件。", "Adjust the order, favorites, notes, or search filters."))
                )
            }
        }
    }
}

private struct DailyObservationCard: View {
    let species: MetalInsectCatalog.Species
    let language: AppLanguage
    let isComplete: Bool
    let streak: Int
    let open: () -> Void

    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en, language: language) }

    var body: some View {
        Button(action: open) {
            HStack(spacing: 14) {
                Image(systemName: isComplete ? "checkmark.circle.fill" : "eye.circle.fill")
                    .font(.system(size: 34, weight: .medium))
                    .foregroundStyle(Color(hex: species.accent))
                    .frame(width: 56, height: 56)
                    .background(Color(hex: species.accent).opacity(0.16), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text(isComplete ? copy("今日已观察", "Observed today") : copy("今日观察", "Today’s observation"))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.bronze)
                    Text(species.name)
                        .font(AppTheme.display(.headline))
                        .foregroundStyle(AppTheme.ink)
                    Text(
                        isComplete
                            ? copy("连续观察 \(streak) 天", "\(streak)-day observation streak")
                            : copy("从一个招牌结构开始观察", "Start with one signature structure")
                    )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "arrow.right.circle.fill")
                    .font(.title3)
                    .foregroundStyle(AppTheme.bronze)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(AppTheme.bronze.opacity(0.1), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityIdentifier("daily-observation")
        .accessibilityLabel(copy("今日观察：\(species.name)", "Today’s observation: \(species.name)"))
        .accessibilityHint(copy("打开这个免费标本的三维观察台", "Open this free specimen in the 3D observation desk"))
    }
}

private struct SpeciesTile: View {
    let species: MetalInsectCatalog.Species
    let language: AppLanguage
    let isLocked: Bool
    var isCollected = false

    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en, language: language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .bottomLeading) {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(hex: species.accent).opacity(0.25))
                    .overlay {
                        if let url = Bundle.main.url(forResource: "specimen-\(species.id)", withExtension: "jpg"),
                           let thumbnail = UIImage(contentsOfFile: url.path) {
                            Image(uiImage: thumbnail)
                                .resizable()
                                .scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .accessibilityHidden(true)
                        } else {
                            Image(systemName: "cube.transparent")
                                .font(.system(size: 38, weight: .light))
                                .foregroundStyle(Color(hex: species.accent))
                                .accessibilityHidden(true)
                        }
                    }
                Text(copy("METAL 标本", "METAL SPECIMEN"))
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                    .padding(8)
                if isLocked {
                    Image(systemName: "lock.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(9)
                        .background(AppTheme.bronze, in: Circle())
                        .padding(9)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
                // 收集册：在野外记过观察的物种点亮
                if isCollected {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.title3)
                        .foregroundStyle(AppTheme.bronze)
                        .padding(8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .accessibilityLabel(copy("已在野外见过", "Seen in the field"))
                }
            }
            .frame(height: 102)
            Text(species.name).font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink).lineLimit(1)
            // 拼音只对中文用户有意义；其他语言的卡片上它只是一行看不懂的注音
            if language.resolved.usesChineseCatalog, let pinyin = species.pinyin {
                Text(pinyin)
                    .font(.caption).foregroundStyle(AppTheme.bronze).lineLimit(1)
            }
            Text(species.latin).font(AppTheme.scientific()).foregroundStyle(.secondary).lineLimit(1)
            if isLocked {
                Label(copy("完整图鉴", "Full catalog"), systemImage: "lock")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.bronze)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct MetalLessonScreen: View {
    @Bindable var model: AppModel
    let onAbout: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let catalog = MetalInsectCatalog.load()
    @State private var focusedAnchor: String?
    @State private var selectedAnswer: [String: Int] = [:]
    @State private var isMotionTouring = false
    @State private var reviewQuestionID: String?

    private var english: Bool { catalog.language == .en }
    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en) }

    private var species: MetalInsectCatalog.Species? {
        catalog.insects.first(where: { $0.id == model.speciesID }) ?? catalog.insects.first
    }

    private var guide: MetalInsectCatalog.Guide? {
        species.flatMap { catalog.guides[$0.id] }
    }

    private var tourAnchors: [String] {
        guide?.lesson.compactMap(\.anchor) ?? []
    }

    private var motionTourKey: String {
        "\(species?.id ?? "unavailable")-\(isMotionTouring)"
    }

    var body: some View {
        Group {
            if let species, let guide {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 7) {
                            Text(copy("沉浸式讲解", "IMMERSIVE LESSON")).font(.caption.weight(.bold)).foregroundStyle(AppTheme.bronze)
                            Text(species.name).font(AppTheme.display(.largeTitle, weight: .bold)).foregroundStyle(AppTheme.ink)
                            Text(copy("点选段落，让 Metal 标本对准对应的身体部位。", "Select a passage to focus the Metal specimen on that body part."))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }

                        MetalInsectView(
                            species: species, spin: isMotionTouring && !reduceMotion, mode: .normal,
                            focusedAnchor: species.hotspots.first(where: { $0.anchor == focusedAnchor })?.id,
                            preservesMotionWhileFocusing: isMotionTouring && !reduceMotion,
                            zoomToken: 0, resetToken: 0,
                            onSelectHotspot: { id in focusedAnchor = species.hotspots.first(where: { $0.id == id })?.anchor },
                            onError: { _ in }
                        )
                        .frame(height: 270)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))

                        SectionLabel(copy("逐步观察", "Step-by-step observation"), systemImage: "eye")
                        ForEach(Array(guide.lesson.enumerated()), id: \.element.id) { index, step in
                            Button {
                                isMotionTouring = false
                                focusedAnchor = step.anchor
                            } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    Text("\(index + 1)").font(.caption.weight(.bold)).foregroundStyle(.white)
                                        .frame(width: 26, height: 26).background(AppTheme.bronze, in: Circle())
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(step.title).font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink)
                                        Text(step.body).font(.subheadline).foregroundStyle(.secondary)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer(minLength: 0)
                                    if step.anchor != nil { Image(systemName: "scope").foregroundStyle(AppTheme.bronze) }
                                }
                                .padding(14)
                                .background(focusedAnchor == step.anchor && step.anchor != nil ? AppTheme.bronze.opacity(0.13) : Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }
                            .buttonStyle(PressableButtonStyle())
                        }

                        MotionStoryCard(
                            story: guide.motion,
                            isTouring: isMotionTouring,
                            canTour: !tourAnchors.isEmpty,
                            reducesMotion: reduceMotion
                        ) {
                            isMotionTouring.toggle()
                        }
                        StoryCard(story: guide.habitat, title: copy("栖境与生态", "Habitat and ecology"), symbol: "leaf")

                        SectionLabel(copy("快速测验", "Quick quiz"), systemImage: "checkmark.seal")
                        Text(copy("本页测验：已掌握 \(model.learningProgress.correctCount(for: species.id)) / \(guide.quiz.count)", "This lesson: \(model.learningProgress.correctCount(for: species.id)) / \(guide.quiz.count) mastered"))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(AppTheme.bronze)
                            .accessibilityIdentifier("lesson-progress")
                        if let reviewQuestion = guide.quiz.first(where: { $0.id == reviewQuestionID }) {
                            Label(copy("复习重点：\(reviewQuestion.question)", "Review focus: \(reviewQuestion.question)"), systemImage: "arrow.clockwise.circle.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.bronze)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(AppTheme.bronze.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .accessibilityIdentifier("lesson-review-focus")
                        }
                        ForEach(guide.quiz) { question in
                            QuizCard(question: question, selected: Binding(
                                get: { selectedAnswer[question.id] },
                                set: { selectedAnswer[question.id] = $0 }
                            )) { selected in
                                model.learningProgress.record(
                                    speciesID: species.id, questionID: question.id,
                                    selectedIndex: selected, correctIndex: question.answer
                                )
                                if question.id == reviewQuestionID, selected == question.answer {
                                    reviewQuestionID = nil
                                }
                            } onAsk: {
                                model.askForQuizReview(question.question)
                            }
                            .id(question.id)
                            .accessibilityIdentifier("lesson-quiz-\(question.id)")
                        }
                    }
                    .padding()
                    }
                    .onAppear {
                        restoreAnswers()
                        restoreReviewTarget(for: species, using: proxy)
                    }
                    .onChange(of: model.speciesID) { _, _ in
                        isMotionTouring = false
                        restoreAnswers()
                        restoreReviewTarget(for: species, using: proxy)
                    }
                }
            } else {
                ContentUnavailableView(copy("讲解资源不可用", "Lesson resources unavailable"), systemImage: "book.closed")
            }
        }
        .background(AppTheme.paper)
        .navigationTitle(copy("讲解", "Learn"))
        .accessibilityIdentifier("screen-lesson")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { Button(action: onAbout) { Label(copy("关于", "About"), systemImage: "info.circle") } }
            ToolbarItem(placement: .topBarTrailing) { AppearanceToggle(model: model) }
        }
        .task(id: motionTourKey) { @MainActor in
            guard isMotionTouring, !tourAnchors.isEmpty else { return }
            var index = 0
            while !Task.isCancelled {
                focusedAnchor = tourAnchors[index]
                try? await Task.sleep(for: .seconds(3))
                index = (index + 1) % tourAnchors.count
            }
        }
    }

    private func restoreAnswers() {
        guard let species, let guide else { return }
        selectedAnswer = Dictionary(uniqueKeysWithValues: guide.quiz.compactMap { question in
            model.learningProgress.selectedAnswer(for: species.id, questionID: question.id).map { (question.id, $0) }
        })
    }

    private func restoreReviewTarget(for species: MetalInsectCatalog.Species, using proxy: ScrollViewProxy) {
        reviewQuestionID = model.takeLessonReviewQuestionID(for: species.id)
        guard let reviewQuestionID else { return }
        withAnimation(.easeInOut(duration: 0.25)) {
            proxy.scrollTo(reviewQuestionID, anchor: .center)
        }
    }
}

enum PhotoImportError: Error { case invalidImage }

struct MetalNotesScreen: View {
    @Bindable var model: AppModel
    let onAbout: () -> Void
    private let catalog = MetalInsectCatalog.load()
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var inspectedPhoto: InsectFieldPhoto?
    @State private var photoError: String?
    @State private var isConfirmingClearNote = false

    private var english: Bool { catalog.language == .en }
    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en) }

    private var species: MetalInsectCatalog.Species? {
        catalog.insects.first(where: { $0.id == model.speciesID }) ?? catalog.insects.first
    }
    private var totalQuizCount: Int { catalog.guides.values.reduce(0) { $0 + $1.quiz.count } }
    private var reviewSpecies: MetalInsectCatalog.Species? {
        model.learningProgress.nextReviewSpeciesID().flatMap { id in catalog.insects.first(where: { $0.id == id }) }
    }
    var body: some View {
        Group {
            if let species {
                let addPhotoLabel = copy("添加观察照片", "Add observation photo")
                Form {
                    Section(copy("学习足迹", "Learning progress")) {
                        let summary = model.learningProgress.summary(totalQuestions: totalQuizCount)
                        LabeledContent(copy("已答题", "Answered"), value: "\(summary.answered) / \(summary.totalQuestions)")
                        LabeledContent(copy("已掌握", "Mastered"), value: copy("\(summary.correct) 题", "\(summary.correct) \(summary.correct == 1 ? "question" : "questions")"))
                        if let reviewSpecies {
                            Button {
                                guard let questionID = model.learningProgress.nextReviewQuestionID(for: reviewSpecies.id) else { return }
                                model.reviewQuiz(speciesID: reviewSpecies.id, speciesName: reviewSpecies.name, questionID: questionID)
                            } label: {
                                Label(copy("复习 \(reviewSpecies.name) 的错题", "Review missed questions for \(reviewSpecies.name)"), systemImage: "arrow.clockwise")
                            }
                            .accessibilityIdentifier("learning-review")
                        } else if summary.answered == 0 {
                            Label(copy("完成一次测验后，这里会给出复习建议。", "Complete a quiz to get a review recommendation here."), systemImage: "flag.checkered")
                                .font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            Label(copy("已答题目暂时都掌握了。", "All answered questions are currently mastered."), systemImage: "checkmark.seal")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Section {
                        LabeledContent(copy("当前标本", "Current specimen"), value: species.name)
                        Text(species.summary).font(.subheadline).foregroundStyle(.secondary)
                    } header: { Text(copy("田野笔记", "Field notes")) }
                    Section(copy("记录", "Note")) {
                        Menu {
                            Button(copy("外形观察", "Appearance")) {
                                model.fieldNotes.appendTemplate(
                                    copy("外形：\n\n颜色与纹理：\n\n最显眼的结构：", "Appearance:\n\nColor and texture:\n\nMost distinctive structure:"),
                                    for: species.id
                                )
                            }
                            .accessibilityIdentifier("note-template-appearance")
                            Button(copy("行为与环境", "Behavior and environment")) {
                                model.fieldNotes.appendTemplate(
                                    copy("行为：\n\n出现的环境：\n\n时间与天气：", "Behavior:\n\nSetting:\n\nTime and weather:"),
                                    for: species.id
                                )
                            }
                            .accessibilityIdentifier("note-template-behavior")
                            Button(copy("待确认的问题", "Question to follow up")) {
                                model.fieldNotes.appendTemplate(
                                    copy("我还想确认：\n\n可以观察的线索：", "I still want to confirm:\n\nClues to observe:"),
                                    for: species.id
                                )
                            }
                            .accessibilityIdentifier("note-template-question")
                        } label: {
                            Label(copy("插入观察模板", "Insert observation template"), systemImage: "text.badge.plus")
                        }
                        .accessibilityIdentifier("note-template-menu")

                        TextEditor(text: Binding(
                            get: { model.fieldNotes.text(for: species.id) },
                            set: { model.fieldNotes.edit($0, for: species.id) }
                        ))
                            .frame(minHeight: 220)
                            .accessibilityLabel(copy("\(species.name) 的田野笔记", "Field notes for \(species.name)"))
                    }
                    let sightings = model.sightings.sightings(for: species.id)
                    Section {
                        Button {
                            model.beginNewSighting(speciesID: species.id)
                        } label: {
                            Label(copy("记一次观察", "Log a sighting"), systemImage: "plus.circle")
                        }
                        .accessibilityIdentifier("add-sighting")
                        if sightings.isEmpty {
                            Text(copy("每次在野外看到它，都可以单独记一笔：时间、地点、天气和照片。", "Log each time you see it in the field: when, where, the weather, and photos."))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        ForEach(sightings) { sighting in
                            Button { model.beginSightingEdit(sighting) } label: {
                                SightingRow(
                                    sighting: sighting,
                                    photoCount: model.fieldPhotos.photos(forSighting: sighting.id).count,
                                    language: model.language
                                )
                            }
                            .accessibilityIdentifier("sighting-\(sighting.id.uuidString)")
                        }
                    } header: {
                        Text(copy("观察记录（\(sightings.count)）", "Sightings (\(sightings.count))"))
                    }
                    Section(copy("观察照片（\(model.fieldPhotos.photos(for: species.id).count)）", "Observation photos (\(model.fieldPhotos.photos(for: species.id).count))")) {
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Label(addPhotoLabel, systemImage: "photo.badge.plus")
                        }
                        .accessibilityIdentifier("add-field-photo")

                        let photos = model.fieldPhotos.photos(for: species.id)
                        if photos.isEmpty {
                            Text(copy("照片只保存在本机，可为标本留下野外观察凭据。", "Photos stay only on this device and can document an observation."))
                                .font(.subheadline).foregroundStyle(.secondary)
                        } else {
                            ScrollView(.horizontal) {
                                LazyHStack(spacing: 12) {
                                    ForEach(photos) { photo in
                                        FieldPhotoThumbnail(photo: photo, store: model.fieldPhotos, language: model.language) {
                                            inspectedPhoto = photo
                                        }
                                    }
                                }
                            }
                            .scrollIndicators(.hidden)
                        }
                    }
                    if !model.fieldNotes.entries.isEmpty {
                        Section(copy("已记录 \(model.fieldNotes.entries.count)", "Recorded notes (\(model.fieldNotes.entries.count))")) {
                            ForEach(model.fieldNotes.entries) { entry in
                                let entryName = catalog.insects.first(where: { $0.id == entry.speciesID })?.name ?? entry.speciesID
                                Button {
                                    guard let target = catalog.insects.first(where: { $0.id == entry.speciesID }) else { return }
                                    _ = model.selectSpecies(id: target.id, name: target.name)
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(entryName)
                                            .foregroundStyle(.primary)
                                        Text(entry.text).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                }
                            }
                        }
                    }
                    Section {
                        ShareLink(item: exportLearningProfile) {
                            Label(copy("导出我的学习档案", "Export my learning profile"), systemImage: "square.and.arrow.up.on.square")
                        }
                        .accessibilityIdentifier("export-learning-profile")
                        ShareLink(item: exportText(for: species)) { Label(copy("导出当前笔记", "Export current note"), systemImage: "square.and.arrow.up") }
                        if !model.fieldNotes.entries.isEmpty {
                            ShareLink(item: exportAllText) {
                                Label(copy("导出全部笔记（\(model.fieldNotes.entries.count)）", "Export all notes (\(model.fieldNotes.entries.count))"), systemImage: "square.and.arrow.up.on.square")
                            }
                        }
                        Button(copy("清空本物种笔记", "Clear this specimen’s note"), role: .destructive) { isConfirmingClearNote = true }
                            .confirmationDialog(copy("清空这条笔记？", "Clear this note?"), isPresented: $isConfirmingClearNote, titleVisibility: .visible) {
                                Button(copy("清空", "Clear"), role: .destructive) { model.fieldNotes.clear(speciesID: species.id) }
                            } message: {
                                Text(copy("此操作无法撤销。", "This can’t be undone."))
                            }
                    }
                }
            } else {
                ContentUnavailableView(copy("笔记资源不可用", "Notes resources unavailable"), systemImage: "book.closed")
            }
        }
        .navigationTitle(copy("笔记", "Notes"))
        .accessibilityIdentifier("screen-notes")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { Button(action: onAbout) { Label(copy("关于", "About"), systemImage: "info.circle") } }
            ToolbarItem(placement: .topBarTrailing) { AppearanceToggle(model: model) }
        }
        .onDisappear {
            model.fieldNotes.flush()
            model.fieldPhotos.flush()
        }
        .onChange(of: selectedPhotoItem) { _, item in
            guard let item else { return }
            Task {
                do {
                    guard let originalData = try await item.loadTransferable(type: Data.self),
                          let data = await Task.detached(priority: .userInitiated, operation: {
                              InsectPhotoPipeline.prepare(originalData)
                          }).value else { throw PhotoImportError.invalidImage }
                    try Task.checkCancellation()
                    try model.fieldPhotos.add(data: data, speciesID: species?.id ?? model.speciesID)
                } catch {
                    photoError = copy("无法导入这张照片，请换一张图片重试。", "This photo could not be imported. Try another image.")
                }
                selectedPhotoItem = nil
            }
        }
        .sheet(item: $inspectedPhoto) { photo in
            FieldPhotoViewer(photo: photo, store: model.fieldPhotos, language: model.language)
        }
        // 草稿在 model.sightingEdit 里。不挂 onDismiss 去清草稿：折叠/展开重建视图树时旧 sheet
        // 也会被收起，那时清掉就前功尽弃。有改动时编辑器禁止下滑关闭，所以不会留下孤儿照片。
        .sheet(item: $model.sightingEdit) { session in
            SightingEditor(
                model: model,
                speciesName: catalog.insects.first(where: { $0.id == session.draft.speciesID })?.name ?? session.draft.speciesID,
                language: model.language
            )
        }
        .alert(copy("照片导入失败", "Photo import failed"), isPresented: Binding(
            get: { photoError != nil }, set: { if !$0 { photoError = nil } }
        )) { Button(copy("好", "OK"), role: .cancel) { photoError = nil } } message: { Text(photoError ?? "") }
    }

    private func exportText(for species: MetalInsectCatalog.Species) -> String {
        let note = model.fieldNotes.text(for: species.id).trimmingCharacters(in: .whitespacesAndNewlines)
        var text = "# \(species.name)\n\n\(note.isEmpty ? copy("（暂无笔记）", "(No notes yet)") : note)\n\n"
        if let sightings = sightingsMarkdown(onlyFor: species.id) {
            text += "## " + copy("观察记录", "Sightings") + "\n\n" + sightings + "\n"
        }
        return text + "— \(copy("昆虫世界 Metal 图鉴", "Insect World Metal Catalog"))"
    }

    private var exportAllText: String {
        var text = model.fieldNotes.exportMarkdown(nameForSpeciesID: { id in
            catalog.insects.first(where: { $0.id == id })?.name
        }, language: catalog.language)
        if let sightings = sightingsMarkdown(onlyFor: nil) {
            text += "\n## " + copy("观察记录", "Sightings") + "\n\n" + sightings
        }
        return text
    }

    /// 观察记录的 Markdown；onlyFor 给定时只导出该物种
    private func sightingsMarkdown(onlyFor speciesID: String?) -> String? {
        model.sightings.markdown(
            nameForSpeciesID: { id in catalog.insects.first(where: { $0.id == id })?.name },
            photoCount: { model.fieldPhotos.photos(forSighting: $0).count },
            language: model.language,
            speciesFilter: speciesID
        )
    }

    private var exportLearningProfile: String {
        InsectLearningProfileExporter(
            catalog: catalog,
            favorites: model.favorites,
            notes: model.fieldNotes,
            progress: model.learningProgress,
            questionHistory: model.questionHistory,
            fieldPhotos: model.fieldPhotos,
            sightings: model.sightings
        ).markdown()
    }
}

struct FieldPhotoThumbnail: View {
    let photo: InsectFieldPhoto
    let store: InsectFieldPhotoStore
    let language: AppLanguage
    let onOpen: () -> Void
    @State private var isConfirmingDelete = false
    @State private var image: UIImage?

    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en, language: language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                Button(action: onOpen) {
                    Group {
                        if let image {
                            Image(uiImage: image).resizable().scaledToFill()
                        } else {
                            ProgressView()
                        }
                    }
                    .frame(width: 132, height: 106)
                    .background(Color.secondary.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(copy("查看观察照片", "View observation photo"))

                // 角上的小 ✕ 很容易误触，删除前先确认
                Button(role: .destructive) { isConfirmingDelete = true } label: {
                    Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .black.opacity(0.55))
                }
                .padding(5)
                .accessibilityLabel(copy("删除观察照片", "Delete observation photo"))
            }

            TextField(copy("添加说明", "Add caption"), text: Binding(
                get: { photo.caption ?? "" },
                set: { store.editCaption($0, for: photo) }
            ))
            .font(.caption)
            .textFieldStyle(.roundedBorder)
            .frame(width: 132)
            .accessibilityLabel(copy("观察照片说明", "Observation photo caption"))
        }
        .accessibilityIdentifier("field-photo-\(photo.id.uuidString)")
        .confirmationDialog(copy("删除这张观察照片？", "Delete this observation photo?"), isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button(copy("删除", "Delete"), role: .destructive) { store.remove(photo) }
        } message: {
            Text(copy("此操作无法撤销。", "This can’t be undone."))
        }
        .task(id: photo.filename) {
            // 132pt 的缩略图在 3x 屏上约 400 像素，没必要解整张原图
            image = await store.image(for: photo, maxPixelSize: 400)
        }
    }
}

struct FieldPhotoViewer: View {
    let photo: InsectFieldPhoto
    let store: InsectFieldPhotoStore
    let language: AppLanguage
    @Environment(\.dismiss) private var dismiss
    @State private var isConfirmingDelete = false
    @State private var image: UIImage?

    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en, language: language) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Group {
                        if let image {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                        } else {
                            ContentUnavailableView(copy("照片文件不可用", "Photo file unavailable"), systemImage: "photo")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                    VStack(alignment: .leading, spacing: 8) {
                        Text(copy("观察说明", "Observation caption")).font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink)
                        Text(photo.caption ?? ("(" + copy("暂无说明", "No caption") + ")")).font(.body).foregroundStyle(.secondary)
                        Text(photo.createdAt.formatted(date: .long, time: .shortened))
                            .font(AppTheme.scientific()).foregroundStyle(.tertiary)
                    }
                }
                .padding()
            }
            .navigationTitle(copy("观察照片", "Observation photo"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(copy("关闭", "Close")) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(copy("删除", "Delete"), role: .destructive) { isConfirmingDelete = true }
                        .confirmationDialog(copy("删除这张观察照片？", "Delete this observation photo?"), isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                            Button(copy("删除", "Delete"), role: .destructive) {
                                store.remove(photo)
                                dismiss()
                            }
                        } message: {
                            Text(copy("此操作无法撤销。", "This can’t be undone."))
                        }
                }
            }
        }
        .task(id: photo.filename) {
            // 存储时已压到 2048px 以内；放到后台解码，不卡主线程
            image = await store.image(for: photo, maxPixelSize: 2048)
        }
    }
}

struct MetalAskScreen: View {
    @Bindable var model: AppModel
    let onAbout: () -> Void
    @State private var question = ""
    @State private var answer: InsectQuestionAnswerer.Answer?
    @State private var didNotFindAnswer = false
    @State private var isRequestingAI = false
    @State private var isShowingOfflineAnswer = false
    @State private var isShowingOnlineAIConsent = false
    @State private var isShowingAIUpgradePrompt = false
    @State private var requestTask: Task<Void, Never>?
    @State private var fallbackSpeciesID: String?
    @FocusState private var isQuestionFocused: Bool
    private let answerer = InsectQuestionAnswerer()
    private let deepSeek = DeepSeekQuestionService()
    private let catalog = MetalInsectCatalog.load()
    private static let resultCardID = "ask-result-card"

    private var english: Bool { catalog.language == .en }
    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en) }
    private var fallbackSpecies: MetalInsectCatalog.Species? {
        guard let fallbackSpeciesID else { return nil }
        return catalog.insects.first(where: { $0.id == fallbackSpeciesID })
    }

    private var suggestions: [String] {
        [
            copy("帝王蝶迁徙到哪里？", "Where does the monarch butterfly migrate?"),
            copy("大蚊会叮人吸血吗？", "Do crane flies bite or drink blood?"),
            copy("熊蜂为什么会声波授粉？", "Why do bumblebees buzz-pollinate?"),
            copy("怎么认出德国小蠊？", "How can I identify a German cockroach?")
        ]
    }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    // 本版回答全部来自离线图鉴匹配，不称作 AI，免得与实际功能不符
                    Label(InsectWorldReleaseFeatures.aiSubscriptionsEnabled ? copy("问虫 AI", "Ask Insect AI") : copy("离线问答", "Offline Q&A"),
                          systemImage: InsectWorldReleaseFeatures.aiSubscriptionsEnabled ? "sparkles" : "questionmark.bubble")
                        .font(.caption.weight(.bold)).foregroundStyle(AppTheme.bronze)
                    Text(copy("把好奇心交给图鉴", "Let the catalog answer your curiosity"))
                        .font(AppTheme.display(.largeTitle, weight: .bold)).foregroundStyle(AppTheme.ink)
                    Text(InsectWorldReleaseFeatures.aiSubscriptionsEnabled
                        ? copy("AI Pro 提供基于内置图鉴的 DeepSeek V4 Flash 在线讲解；所有用户均可使用本地离线回答。不会发送笔记、照片或问答历史。", "AI Pro provides DeepSeek V4 Flash explanations grounded in the bundled catalog; local offline answers are available to everyone. Notes, photos, and question history are never sent.")
                        : copy("使用内置图鉴进行本地离线问答，不会发送笔记、照片或问答历史。", "Ask questions using the bundled offline catalog. Notes, photos, and question history are never sent."))
                        .font(.subheadline).foregroundStyle(.secondary)
                    if !model.purchases.hasAIPro && model.aiTrial.isAvailable {
                        let trialRemaining = model.aiTrial.remaining
                        Label(copy("免费试用：还可获得 \(trialRemaining) 次在线讲解", "Free trial: \(trialRemaining) online explanations left"), systemImage: "gift")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.bronze)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(AppTheme.bronze.opacity(0.12), in: Capsule())
                            .accessibilityIdentifier("ask-ai-trial-remaining")
                    }
                }

                HStack(spacing: 10) {
                    TextField(copy("例如：帝王蝶怎样导航？", "For example: How does a monarch butterfly navigate?"), text: $question)
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.search)
                        .onSubmit(ask)
                        .focused($isQuestionFocused)
                        .accessibilityIdentifier("ask-question")
                    Button(action: ask) {
                        Label(copy("提问", "Ask"), systemImage: "arrow.up.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isRequestingAI)
                    .accessibilityIdentifier("ask-submit")
                }

                Menu {
                    Button {
                        fallbackSpeciesID = model.speciesID
                    } label: {
                        Label(copy("跟随当前 3D 标本", "Follow current 3D specimen"), systemImage: fallbackSpeciesID == model.speciesID ? "checkmark" : "cube.transparent")
                    }
                    Divider()
                    ForEach(catalog.insects.filter { model.purchases.canOpen(speciesID: $0.id) }) { species in
                        Button {
                            fallbackSpeciesID = species.id
                        } label: {
                            Label(species.name, systemImage: fallbackSpeciesID == species.id ? "checkmark" : "circle")
                        }
                    }
                } label: {
                    Label(
                        copy("备用讲解标本：", "Fallback specimen: ") + (fallbackSpecies?.name ?? copy("未选择", "Not selected")),
                        systemImage: "cube.transparent"
                    )
                    .font(.subheadline.weight(.medium))
                }
                .accessibilityIdentifier("ask-fallback-species")

                Text(copy("如果问题未写明物种，可在这里选择标本作依据；写明物种时会优先自动匹配。", "For a question without a species name, choose a specimen here as its evidence. Named-species questions still use automatic matching first."))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if isRequestingAI {
                    HStack(spacing: 9) {
                        ProgressView()
                        Text(copy("正在生成图鉴讲解…", "Generating a catalog-grounded explanation…"))
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("ask-ai-loading")
                } else if isShowingOfflineAnswer, answer != nil {
                    Label(copy("当前显示本地离线回答", "Showing the local offline answer"), systemImage: "wifi.slash")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("ask-offline-fallback")
                }

                if isShowingAIUpgradePrompt && InsectWorldReleaseFeatures.aiSubscriptionsEnabled {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "sparkles")
                            .foregroundStyle(AppTheme.bronze)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(model.aiTrial.remaining == 0
                                ? copy("免费在线讲解已用完", "Your free online explanations are used up")
                                : copy("想继续获得在线讲解？", "Want an online explanation too?"))
                                .font(.subheadline.weight(.semibold))
                                .accessibilityIdentifier("ask-ai-upgrade-title")
                            Text(copy("升级 AI Pro 后，可在同一 Apple 账户的 iPhone 与 iPad 上使用基于内置图鉴的在线讲解。", "Upgrade to AI Pro for catalog-grounded online explanations on your iPhone and iPad with the same Apple Account."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Button(copy("查看 AI Pro", "Explore AI Pro")) {
                                model.showPaywall(.ai)
                            }
                            .font(.subheadline.weight(.semibold))
                            .accessibilityIdentifier("ask-show-ai-paywall")
                        }
                    }
                    .padding(14)
                    .background(AppTheme.bronze.opacity(0.11), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }

                if let answer {
                    answerCard(answer).id(Self.resultCardID)
                } else if didNotFindAnswer {
                    noAnswerCard.id(Self.resultCardID)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Label(copy("从这些问题开始", "Start with these questions"), systemImage: "bubble.left.and.bubble.right")
                            .font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink)
                        Text(copy("可问形态、食性、迁徙、栖境、生命周期和识别方法。", "Ask about anatomy, diet, migration, habitat, life cycle, and identification."))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text(copy("试试这样问", "Try asking")).font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink)
                    ForEach(Array(suggestions.enumerated()), id: \.offset) { index, suggestion in
                        Button {
                            question = suggestion
                            ask()
                        } label: {
                            Label(suggestion, systemImage: "arrow.up.right")
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .accessibilityIdentifier("ask-suggestion-\(index)")
                    }
                }

                if !model.questionHistory.records.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(copy("最近问过", "Recent questions")).font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink)
                            Spacer()
                            Button(copy("清除", "Clear")) { model.questionHistory.clear() }
                                .font(.subheadline)
                        }
                        ForEach(model.questionHistory.records.prefix(4)) { record in
                            Button {
                                restore(record)
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(record.question).foregroundStyle(AppTheme.ink)
                                    Text(record.speciesName).font(AppTheme.scientific()).foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(PressableButtonStyle())
                            .accessibilityIdentifier("ask-history-\(record.id.uuidString)")
                        }
                    }
                    .padding(16)
                    .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
            }
            .padding()
        }
        // 回答卡出现在建议问题之上，竖屏 iPhone 上它的主按钮常落在悬浮标签栏后面；
        // 把卡片底边滚到标签栏上方，让主按钮完整露出，免得用户点到标签栏。
        .onChange(of: answer?.text) { _, text in
            guard text != nil else { return }
            withAnimation(.easeInOut(duration: 0.25)) { proxy.scrollTo(Self.resultCardID, anchor: .bottom) }
        }
        .onChange(of: didNotFindAnswer) { _, notFound in
            guard notFound else { return }
            withAnimation(.easeInOut(duration: 0.25)) { proxy.scrollTo(Self.resultCardID, anchor: .bottom) }
        }
        }
        .background(AppTheme.paper)
        .navigationTitle(copy("问答", "Ask"))
        .accessibilityIdentifier("screen-ask")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { Button(action: onAbout) { Label(copy("关于", "About"), systemImage: "info.circle") } }
            ToolbarItem(placement: .topBarTrailing) { AppearanceToggle(model: model) }
        }
        .onChange(of: question) { _, _ in
            didNotFindAnswer = false
        }
        .onDisappear { requestTask?.cancel() }
        .onAppear(perform: consumeQuestionDraft)
        .sheet(isPresented: $isShowingOnlineAIConsent) {
            OnlineAIConsentView(consent: model.onlineAIConsent) {
                ask()
            }
        }
    }

    private var noAnswerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(copy("暂未在本地图鉴中找到对应资料", "No matching evidence in the local catalog"), systemImage: "magnifyingglass")
                .font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink)
                .accessibilityIdentifier("ask-no-answer")
            Text(InsectWorldReleaseFeatures.aiSubscriptionsEnabled
                ? copy("在线讲解也必须以 63 种内置标本之一为依据。可补充具体物种名称、选择备用讲解标本，或带着原问题到图鉴继续搜索。", "Online explanations also require evidence from one of the 63 bundled specimens. Add a species name, choose a fallback specimen, or continue searching the catalog with this question.")
                : copy("问题需要以 63 种内置标本之一为依据。可补充具体物种名称、选择备用讲解标本，或带着原问题到图鉴继续搜索。", "Answers need evidence from one of the 63 bundled specimens. Add a species name, choose a fallback specimen, or continue searching the catalog with this question."))
                .font(.subheadline).foregroundStyle(.secondary)
            Button {
                model.searchCatalog(for: question)
            } label: {
                Label(copy("在图鉴中继续搜索", "Continue in catalog"), systemImage: "square.grid.2x2")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("ask-search-catalog")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func answerCard(_ answer: InsectQuestionAnswerer.Answer) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(answer.species.name).font(AppTheme.display(.title2, weight: .bold)).foregroundStyle(AppTheme.ink)
                        .accessibilityIdentifier("ask-answer-title")
                    Text(answer.species.latin).font(AppTheme.scientific(.subheadline)).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "checkmark.seal.fill").foregroundStyle(AppTheme.bronze)
            }
            Text(answer.text).font(.body).foregroundStyle(.primary)
            Divider()
            HStack(spacing: 7) {
                Text(copy("资料来源", "Sources")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                ForEach(answer.sources, id: \.self) { source in
                    Text(source).font(.caption.weight(.medium))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(AppTheme.bronze.opacity(0.13), in: Capsule())
                }
            }
            Button {
                if model.selectSpecies(id: answer.species.id, name: answer.species.name) {
                    model.navigate(to: .explore)
                }
            } label: {
                Label(copy("在 3D 中观察 \(answer.species.name)", "View \(answer.species.name) in 3D"), systemImage: "cube.transparent")
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("ask-open-species")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func ask() {
        requestTask?.cancel()
        let submittedQuestion = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !submittedQuestion.isEmpty else { return }
        guard let localAnswer = answerer.answer(to: submittedQuestion)
                ?? fallbackSpecies.flatMap({ answerer.answer(to: submittedQuestion, for: $0) }) else {
            answer = nil
            didNotFindAnswer = true
            isRequestingAI = false
            isShowingOfflineAnswer = false
            isQuestionFocused = false
            return
        }
        guard model.purchases.canOpen(speciesID: localAnswer.species.id) else {
            model.showPaywall(.catalog, lockedSpecimenName: localAnswer.species.name)
            return
        }

        answer = localAnswer
        didNotFindAnswer = false
        isQuestionFocused = false
        // AI Pro uses the subscription; everyone else may spend the free trial before
        // falling back to the offline answer and the upgrade prompt.
        let usesTrial = !model.purchases.hasAIPro
        guard model.purchases.hasAIPro || model.aiTrial.isAvailable else {
            isRequestingAI = false
            isShowingOfflineAnswer = true
            isShowingAIUpgradePrompt = InsectWorldReleaseFeatures.aiSubscriptionsEnabled
            model.questionHistory.append(localAnswer)
            return
        }

        isShowingAIUpgradePrompt = false
        guard model.onlineAIConsent.hasConsented else {
            isRequestingAI = false
            isShowingOfflineAnswer = false
            isShowingOnlineAIConsent = true
            return
        }

        isRequestingAI = true
        isShowingOfflineAnswer = false
        requestTask = Task {
            do {
                let credential: DeepSeekQuestionService.Credential
                if usesTrial {
                    credential = .trial(installID: model.aiTrial.installID)
                } else if let transactionJWS = await model.purchases.activeAIEntitlementJWS() {
                    credential = .subscription(transactionJWS: transactionJWS)
                } else {
                    throw DeepSeekQuestionService.ServiceError.entitlementRequired
                }
                let reply = try await deepSeek.answer(
                    question: submittedQuestion,
                    species: localAnswer.species,
                    language: catalog.language,
                    credential: credential
                )
                if let trialRemaining = reply.trialRemaining {
                    model.aiTrial.record(remaining: trialRemaining)
                    isShowingAIUpgradePrompt = trialRemaining == 0
                }
                try Task.checkCancellation()
                let onlineAnswer = InsectQuestionAnswerer.Answer(
                    question: submittedQuestion,
                    species: localAnswer.species,
                    text: reply.text,
                    sources: [copy("DeepSeek V4 Flash", "DeepSeek V4 Flash"), copy("内置图鉴", "Bundled catalog")]
                )
                answer = onlineAnswer
                isShowingOfflineAnswer = false
                model.questionHistory.append(onlineAnswer)
            } catch is CancellationError {
                return
            } catch {
                if case DeepSeekQuestionService.ServiceError.trialExhausted = error {
                    model.aiTrial.markExhausted()
                    isShowingAIUpgradePrompt = true
                }
                answer = localAnswer
                isShowingOfflineAnswer = true
                model.questionHistory.append(localAnswer)
            }
            isRequestingAI = false
        }
    }

    private func restore(_ record: InsectQuestionRecord) {
        guard let species = catalog.insects.first(where: { $0.id == record.speciesID }) else { return }
        question = record.question
        answer = InsectQuestionAnswerer.Answer(
            question: record.question, species: species, text: record.answer, sources: record.sources
        )
    }

    private func consumeQuestionDraft() {
        guard let draft = model.takeQuestionDraft() else { return }
        question = draft
        ask()
    }
}

private struct SectionLabel: View {
    let title: String
    let systemImage: String
    init(_ title: String, systemImage: String) { self.title = title; self.systemImage = systemImage }
    var body: some View { Label(title, systemImage: systemImage).font(.headline) }
}

private struct StoryCard: View {
    let story: MetalInsectCatalog.Guide.Story
    let title: String
    let symbol: String
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(title, systemImage: symbol).font(.caption.weight(.bold)).foregroundStyle(AppTheme.bronze)
            Text(story.title).font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink)
            Text(story.body).font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct MotionStoryCard: View {
    let story: MetalInsectCatalog.Guide.Story
    let isTouring: Bool
    let canTour: Bool
    let reducesMotion: Bool
    let toggleTour: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(AppStrings.text("动态演示", "Motion study"), systemImage: "figure.run")
                .font(.caption.weight(.bold)).foregroundStyle(AppTheme.bronze)
            Text(story.title).font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink)
            Text(story.body).font(.subheadline).foregroundStyle(.secondary)
            Button(action: toggleTour) {
                Label(isTouring ? AppStrings.text("停止动态导览", "Stop motion tour") : AppStrings.text("开始动态导览", "Start motion tour"), systemImage: isTouring ? "stop.fill" : "play.fill")
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canTour)
            .accessibilityIdentifier("lesson-motion-tour")
            if isTouring {
                Text(reducesMotion ? AppStrings.text("正在依次聚焦相关身体部位；已关闭自动转台。", "Focusing on each body part in sequence; automatic rotation is off.") : AppStrings.text("正在依次聚焦相关身体部位，并以移动侧光展示体表细节。", "Focusing on each body part with moving side light to reveal surface detail."))
                    .font(.caption).foregroundStyle(AppTheme.bronze)
                    .accessibilityIdentifier("lesson-motion-status")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct QuizCard: View {
    let question: MetalInsectCatalog.Guide.QuizQuestion
    @Binding var selected: Int?
    let onSelect: (Int) -> Void
    let onAsk: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text(question.question).font(.headline)
            ForEach(question.options.indices, id: \.self) { index in
                Button {
                    selected = index
                    onSelect(index)
                } label: {
                    HStack(alignment: .top) {
                        Image(systemName: selected == index ? "largecircle.fill.circle" : "circle")
                        Text(question.options[index]).multilineTextAlignment(.leading)
                        Spacer()
                    }.foregroundStyle(.primary)
                }.buttonStyle(.plain)
            }
            if let selected {
                Label(selected == question.answer ? AppStrings.text("回答正确。\(question.explain)", "Correct. \(question.explain)") : AppStrings.text("再想想。\(question.explain)", "Try again. \(question.explain)"), systemImage: selected == question.answer ? "checkmark.seal.fill" : "lightbulb")
                    .font(.subheadline).foregroundStyle(selected == question.answer ? .green : .secondary)
                if selected != question.answer {
                    Button(action: onAsk) {
                        Label(AppStrings.text("让问虫讲解这道题", "Ask Insect to explain this question"), systemImage: "text.bubble")
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .padding(16).background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

extension Color {
    init(hex: String) {
        let value = UInt64(hex.dropFirst(), radix: 16) ?? 0
        self.init(red: Double((value >> 16) & 0xff) / 255, green: Double((value >> 8) & 0xff) / 255, blue: Double(value & 0xff) / 255)
    }
}

private func matchesPinyin(_ pinyin: String?, query: String) -> Bool {
    let query = query.lowercased().replacingOccurrences(of: " ", with: "")
    guard query.count >= 2, query.allSatisfy({ $0.isASCII && $0.isLetter }), let pinyin else { return false }
    let normalized = pinyin
        .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "zh_Hans"))
        .lowercased()
    let syllables = normalized.split(whereSeparator: { $0.isWhitespace || "（）()".contains($0) })
    let full = syllables.joined()
    let initials = syllables.compactMap(\.first).map(String.init).joined()
    // 输入法常用 v 表示 ü；folding 后的 u 也保留为标准查询形式。
    return full.contains(query) || full.replacingOccurrences(of: "u", with: "v").contains(query) || initials.contains(query)
}
