import SwiftUI

struct MetalExplorerScreen: View {
    @Bindable var model: AppModel
    let onAbout: () -> Void
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let catalog = MetalInsectCatalog.load()
    @State private var spin = true
    @State private var mode: MetalInspectionMode = .normal
    @State private var selectedHotspotID: String?
    @State private var zoomToken = 0
    @State private var resetToken = 0
    @State private var showTools = false
    @State private var showCompare = false
    @State private var showCompareAfterToolsDismisses = false
    @State private var metalError: String?

    private var english: Bool { catalog.language == .en }
    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en) }

    private var insect: MetalInsectCatalog.Species? {
        catalog.insects.first(where: { $0.id == model.speciesID }) ?? catalog.insects.first
    }

    private var comparableSpecies: [MetalInsectCatalog.Species] {
        catalog.insects.filter { model.purchases.canOpen(speciesID: $0.id) }
    }

    /// 宽屏：可见高度减去下方「暂停 / 放大 / 工具」和一行提示所需的约 170pt，限制在 320…560。
    static func canvasHeight(visibleHeight: CGFloat, isRegular: Bool) -> CGFloat {
        guard isRegular else { return 400 }
        return min(max(visibleHeight - 170, 320), 560)
    }

    var body: some View {
        Group {
            if let insect {
                ScrollView {
                    VStack(spacing: 16) {
                        MetalInsectView(
                            species: insect,
                            // 工具或对照 sheet 盖住观察台时停转：看不见的标本不该继续 60fps 空转耗电
                            spin: spin && !showTools && !showCompare,
                            mode: mode,
                            focusedAnchor: selectedHotspotID,
                            zoomToken: zoomToken,
                            resetToken: resetToken,
                            onSelectHotspot: { selectedHotspotID = $0 },
                            onError: { metalError = $0 }
                        )
                        // 宽屏按可见高度定画布：写死 520 时 Duo 内屏（高 669pt）下方的操作按钮和提示被挤出首屏。
                        // 窄屏维持原来的 400。
                        .containerRelativeFrame(.vertical) { length, _ in
                            Self.canvasHeight(visibleHeight: length, isRegular: horizontalSizeClass == .regular)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .overlay(alignment: .topLeading) {
                            Label(copy("三维标本", "3D specimen"), systemImage: "cube.transparent")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(.thinMaterial, in: Capsule())
                                .padding(14)
                        }

                        inspectionControls

                        if let hotspot = insect.hotspots.first(where: { $0.id == selectedHotspotID }) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(hotspot.label).font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink)
                                Text(hotspot.note).font(.subheadline).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        } else {
                            Text(copy("拖动旋转，双指缩放，点按彩色圆环观察部位；外接键盘可用方向键、+/- 与 0 操作。", "Drag to rotate, pinch to zoom, and tap a colored ring to inspect a part. With a hardware keyboard, use arrow keys, +/-, and 0."))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        speciesPicker(selectedID: insect.id)
                        specimenDetails(insect)
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 16)
                }
            } else {
                ContentUnavailableView(copy("图鉴资源不可用", "Catalog resources unavailable"), systemImage: "cube.transparent")
            }
        }
        .navigationTitle(insect?.name ?? copy("昆虫世界", "Insect World"))
        .accessibilityIdentifier("screen-explore")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: onAbout) { Label(copy("关于", "About"), systemImage: "info.circle") }
                    .accessibilityIdentifier("about-button")
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                AppearanceToggle(model: model)
                Menu {
                    if let insect {
                        Button { model.favorites.toggle(insect.id) } label: {
                            Label(
                                model.favorites.contains(insect.id) ? copy("取消收藏", "Remove favorite") : copy("收藏标本", "Favorite specimen"),
                                systemImage: model.favorites.contains(insect.id) ? "star.fill" : "star"
                            )
                        }
                        .accessibilityIdentifier("favorite-current-specimen")
                    }
                    Button { model.askAboutCurrentSpecies() } label: {
                        Label(copy("问虫", "Ask insect"), systemImage: "text.bubble")
                    }
                    .accessibilityIdentifier("ask-current-specimen")
                    Button { chooseNextSpecies() } label: { Label(copy("随机发现", "Random discovery"), systemImage: "dice") }
                    ShareLink(item: model.publicShareURL, subject: Text(insect?.name ?? copy("昆虫世界", "Insect World"))) {
                        Label(copy("分享", "Share"), systemImage: "square.and.arrow.up")
                    }
                } label: {
                    Label(copy("标本操作", "Specimen actions"), systemImage: "ellipsis.circle")
                }
                .accessibilityIdentifier("specimen-actions")
            }
        }
        .sheet(isPresented: $showTools, onDismiss: {
            guard showCompareAfterToolsDismisses else { return }
            showCompareAfterToolsDismisses = false
            showCompare = true
        }) { toolSheet }
        .sheet(isPresented: $showCompare) {
            MetalCompareSheet(current: insect, species: comparableSpecies, language: catalog.language) { candidate in
                select(candidate)
            }
        }
        .alert(copy("无法加载三维标本", "Unable to load 3D specimen"), isPresented: Binding(
            get: { metalError != nil },
            set: { if !$0 { metalError = nil } }
        ), actions: {
            Button(copy("好", "OK"), role: .cancel) { metalError = nil }
        }, message: { Text(metalError ?? "") })
        .onAppear {
            if reduceMotion { spin = false }
        }
        .onChange(of: reduceMotion) { _, enabled in
            if enabled { spin = false }
        }
    }

    private var inspectionControls: some View {
        HStack(spacing: 8) {
            controlButton(spin ? copy("暂停", "Pause rotation") : copy("旋转", "Start rotation"), symbol: spin ? "pause" : "play") { spin.toggle() }
            controlButton(copy("放大", "Zoom in"), symbol: "plus.magnifyingglass") { zoomToken += 1 }
            controlButton(copy("工具", "Tools"), symbol: "slider.horizontal.3", prominent: true) { showTools = true }
        }
        .controlSize(.regular)
        .accessibilityElement(children: .contain)
    }

    private func controlButton(_ title: String, symbol: String, prominent: Bool = false, action: @escaping () -> Void) -> some View {
        Group {
            if prominent {
                Button(action: action) {
                    Label(title, systemImage: symbol).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button(action: action) {
                    Label(title, systemImage: symbol).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func specimenDetails(_ insect: MetalInsectCatalog.Species) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(insect.epithet).font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink)
                Text(insect.summary).font(.subheadline).foregroundStyle(.secondary)
            }
            Divider()
            ForEach(insect.facts, id: \.key) { fact in
                LabeledContent(fact.key) {
                    Text(fact.value).multilineTextAlignment(.trailing).foregroundStyle(.secondary)
                }
                .font(.subheadline)
            }
            Divider()
            LabeledContent(copy("分布", "Range")) {
                Text(insect.range).multilineTextAlignment(.trailing).foregroundStyle(.secondary)
            }
            .font(.subheadline)
            LabeledContent(copy("保护状态", "Conservation status")) {
                Text(insect.status).multilineTextAlignment(.trailing).foregroundStyle(.secondary)
            }
            .font(.subheadline)
            if let photoURL = insect.photoURL {
                Link(destination: photoURL) {
                    Label(copy("在 iNaturalist 上看实物图", "See real photos on iNaturalist"), systemImage: "globe")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("open-inaturalist")
                .accessibilityHint(copy("将在浏览器中打开已核对的实物图页面", "Opens the verified real-photo page in your browser"))
            }
            if !insect.relatives.isEmpty {
                Label(copy("近缘与相似物种", "Related and similar species"), systemImage: "arrow.triangle.branch")
                    .font(.headline)
                Text(copy("目录中已有的物种可直接在观察台打开；其余名称保留为分类参考。", "Species already in this catalog can be opened in the observation desk; the remaining names are retained as taxonomic references."))
                    .font(.caption).foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 142), spacing: 8)], spacing: 8) {
                    ForEach(insect.relatives, id: \.self) { relative in
                        if let relatedSpecies = catalog.insects.first(where: { $0.name == relative }) {
                            Button { select(relatedSpecies) } label: {
                                Label(relatedSpecies.name, systemImage: "cube.transparent")
                                    .lineLimit(2)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.bordered)
                            .accessibilityIdentifier("related-species-\(relatedSpecies.id)")
                            .accessibilityHint(copy("在三维观察台打开", "Open in the 3D observation desk"))
                        } else {
                            Label(relative, systemImage: "text.book.closed")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 8)
                                .padding(.horizontal, 10)
                                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .accessibilityLabel(copy("\(relative)，图鉴外近缘种参考", "\(relative), related-species reference outside this catalog"))
                        }
                    }
                }
            }
            Divider()
            Label(copy("生态角色", "Ecological role"), systemImage: "leaf").font(.headline)
            Text(insect.ecology).font(.subheadline).foregroundStyle(.secondary)
            Label(copy("你知道吗", "Did you know?"), systemImage: "sparkles").font(.headline)
            Text(insect.trivia).font(.subheadline).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var toolSheet: some View {
        NavigationStack {
            List {
                Section(copy("观察方式", "Inspection mode")) {
                    ForEach(MetalInspectionMode.allCases) { option in
                        Button {
                            mode = option
                            if option == .normal { selectedHotspotID = nil }
                        } label: {
                            Label(option.title, systemImage: option.systemImage)
                        }
                        .foregroundStyle(mode == option ? AppTheme.bronze : .primary)
                    }
                    Button {
                        // 同一时刻只呈现一层 sheet；工具面板收起后再从同一来源进入对比台。
                        showCompareAfterToolsDismisses = true
                        showTools = false
                    } label: { Label(copy("对比物种", "Compare specimens"), systemImage: "rectangle.split.2x1") }
                }
                if let insect {
                    Section(copy("可观察部位", "Inspectable parts")) {
                        ForEach(insect.hotspots) { hotspot in
                            Button {
                                mode = .normal
                                selectedHotspotID = hotspot.id
                                showTools = false
                            } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(spacing: 8) {
                                        Label(hotspot.label, systemImage: "scope")
                                        Spacer()
                                        if selectedHotspotID == hotspot.id {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(AppTheme.bronze)
                                                .accessibilityHidden(true)
                                        }
                                    }
                                    Text(hotspot.note)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.leading)
                                }
                            }
                            .accessibilityIdentifier("inspection-hotspot-\(hotspot.id)")
                            .accessibilityHint(copy("在三维标本中聚焦这个部位", "Focus this part on the 3D specimen"))
                            .accessibilityValue(selectedHotspotID == hotspot.id ? copy("已选中", "Selected") : copy("未选中", "Not selected"))
                        }
                    }
                }
                Section {
                    Button(role: .none) {
                        selectedHotspotID = nil
                        mode = .normal
                        resetToken += 1
                    } label: {
                        Label(copy("复位观察台", "Reset observation desk"), systemImage: "arrow.counterclockwise")
                    }
                }
            }
            .navigationTitle(copy("观察工具", "Observation tools"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(copy("完成", "Done")) { showTools = false } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func speciesPicker(selectedID: String) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 10) {
                ForEach(catalog.insects) { candidate in
                    Button { select(candidate) } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(candidate.name).font(AppTheme.display(.subheadline)).foregroundStyle(AppTheme.ink).lineLimit(1)
                            Text(candidate.latin).font(AppTheme.scientific()).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .frame(width: 144, alignment: .leading)
                        .padding(12)
                        .background(candidate.id == selectedID ? AppTheme.bronze.opacity(0.16) : Color.secondary.opacity(0.09), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(alignment: .topTrailing) {
                            if !model.purchases.canOpen(speciesID: candidate.id) {
                                Image(systemName: "lock.fill")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(6)
                                    .background(AppTheme.bronze, in: Circle())
                                    .padding(8)
                            }
                        }
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
        }
        .scrollIndicators(.hidden)
        .accessibilityLabel(copy("昆虫图鉴", "Insect catalog"))
    }

    private func select(_ species: MetalInsectCatalog.Species) {
        guard model.selectSpecies(id: species.id, name: species.name) else { return }
        selectedHotspotID = nil
        mode = .normal
    }

    private func chooseNextSpecies() {
        guard let current = insect,
              let index = catalog.insects.firstIndex(of: current),
              !catalog.insects.isEmpty else { return }
        select(catalog.insects[(index * 5 + 3) % catalog.insects.count])
    }
}

private struct MetalCompareSheet: View {
    let current: MetalInsectCatalog.Species?
    let species: [MetalInsectCatalog.Species]
    let language: MetalInsectCatalog.Language
    let onSelect: (MetalInsectCatalog.Species) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var candidateID: String
    @State private var synchronizesCamera = true
    @State private var sharedCameraPose: MetalCameraPose?

    init(
        current: MetalInsectCatalog.Species?,
        species: [MetalInsectCatalog.Species],
        language: MetalInsectCatalog.Language,
        onSelect: @escaping (MetalInsectCatalog.Species) -> Void
    ) {
        self.current = current
        self.species = species
        self.language = language
        self.onSelect = onSelect
        _candidateID = State(initialValue: species.first(where: { $0.id != current?.id })?.id ?? "")
    }

    private var candidate: MetalInsectCatalog.Species? {
        species.first(where: { $0.id == candidateID })
    }

    private var english: Bool { language == .en }
    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en) }

    private var factKeys: [String] {
        guard let current, let candidate else { return [] }
        return (current.facts.map(\.key) + candidate.facts.map(\.key)).reduce(into: []) { keys, key in
            if !keys.contains(key) { keys.append(key) }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let current, let candidate {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            Picker(copy("对照标本", "Comparison specimen"), selection: $candidateID) {
                                ForEach(species.filter { $0.id != current.id }) { insect in
                                    Text(insect.name).tag(insect.id)
                                }
                            }
                            .pickerStyle(.menu)
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Toggle(copy("同步视角", "Sync view"), isOn: $synchronizesCamera)
                                .font(.subheadline.weight(.semibold))
                                .tint(AppTheme.bronze)
                                .accessibilityIdentifier("comparison-sync-camera")
                                .onChange(of: synchronizesCamera) { _, enabled in
                                    if !enabled { sharedCameraPose = nil }
                                }
                                .onChange(of: candidateID) { _, _ in
                                    sharedCameraPose = nil
                                }

                            comparisonPreviews(current: current, candidate: candidate)

                            VStack(spacing: 0) {
                                comparisonRow(copy("目", "Order"), MetalInsectPresentation.orderName(for: current.order, language: language), MetalInsectPresentation.orderName(for: candidate.order, language: language))
                                comparisonRow(copy("分布", "Range"), current.range, candidate.range)
                                comparisonRow(copy("保护状态", "Conservation status"), current.status, candidate.status)
                                comparisonRow(copy("变态方式", "Metamorphosis"), current.metamorphosis, candidate.metamorphosis)
                                ForEach(factKeys, id: \.self) { key in
                                    comparisonRow(key, factValue(key, in: current), factValue(key, in: candidate))
                                }
                            }
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

                            VStack(alignment: .leading, spacing: 10) {
                                Label(copy("生态与趣闻", "Ecology and curiosities"), systemImage: "leaf")
                                    .font(.headline)
                                comparisonNarrative(copy("生态角色", "Ecological role"), current.ecology, candidate.ecology)
                                comparisonNarrative(copy("你知道吗", "Did you know?"), current.trivia, candidate.trivia)
                            }
                            .padding(16)
                            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                            Button {
                                onSelect(candidate)
                                dismiss()
                            } label: {
                                Label(copy("在观察台打开 \(candidate.name)", "Open \(candidate.name) in the observation desk"), systemImage: "cube.transparent")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(AppTheme.bronze)
                        }
                        .padding()
                    }
                    .accessibilityIdentifier("comparison-workbench")
                } else {
                    ContentUnavailableView(copy("没有可对照的标本", "No specimen available for comparison"), systemImage: "rectangle.split.2x1")
                }
            }
            .navigationTitle(copy("对比工作台", "Comparison workbench"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(copy("取消", "Cancel")) { dismiss() } } }
        }
    }

    private func comparisonPreviews(current: MetalInsectCatalog.Species, candidate: MetalInsectCatalog.Species) -> some View {
        HStack(alignment: .top, spacing: 12) {
            specimenPreview(current, role: copy("当前标本", "Current specimen"), identifier: "compare-current-metal")
            Image(systemName: "arrow.left.arrow.right")
                .font(.title3.weight(.semibold))
                .foregroundStyle(AppTheme.bronze)
                .padding(.top, previewHeight * 0.45)
                .accessibilityHidden(true)
            specimenPreview(candidate, role: copy("对照标本", "Comparison specimen"), identifier: "compare-candidate-metal")
        }
        .accessibilityLabel(copy("正在对比 \(current.name) 与 \(candidate.name)", "Comparing \(current.name) and \(candidate.name)"))
    }

    private var previewHeight: CGFloat { horizontalSizeClass == .regular ? 250 : 150 }

    private func specimenPreview(_ insect: MetalInsectCatalog.Species, role: String, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            MetalInsectView(
                species: insect,
                spin: false,
                mode: .normal,
                focusedAnchor: nil,
                zoomToken: 0,
                resetToken: 0,
                cameraPose: synchronizesCamera ? sharedCameraPose : nil,
                onSelectHotspot: { _ in },
                onCameraPoseChange: { pose in
                    guard synchronizesCamera else { return }
                    sharedCameraPose = pose
                },
                onError: { _ in },
                accessibilityIdentifier: identifier
            )
            .frame(height: previewHeight)
            .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
            Text(insect.name).font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink).lineLimit(1).minimumScaleFactor(0.75)
            Text(role).font(.caption.weight(.semibold)).foregroundStyle(AppTheme.bronze)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func comparisonRow(_ title: String, _ lhs: String, _ rhs: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.caption.weight(.bold)).foregroundStyle(AppTheme.bronze)
            HStack(alignment: .top, spacing: 12) {
                Text(lhs).frame(maxWidth: .infinity, alignment: .leading)
                Divider()
                Text(rhs).frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .overlay(alignment: .bottom) { Divider().padding(.horizontal, 16) }
    }

    private func comparisonNarrative(_ title: String, _ lhs: String, _ rhs: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.caption.weight(.bold)).foregroundStyle(AppTheme.bronze)
            HStack(alignment: .top, spacing: 12) {
                Text(lhs).frame(maxWidth: .infinity, alignment: .leading)
                Text(rhs).frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private func factValue(_ key: String, in species: MetalInsectCatalog.Species) -> String {
        species.facts.first(where: { $0.key == key })?.value ?? "—"
    }
}
