import SwiftUI

/// 图鉴顶部的收集册卡片：已收集 N / 63，进度条，以及各目的进度。点开进入「我的观察」。
struct CollectionCard: View {
    let collection: ObservationCollection
    let language: MetalInsectCatalog.Language
    let interfaceLanguage: AppLanguage
    let onOpen: () -> Void

    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en, language: interfaceLanguage) }

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Label(copy("收集册", "Collection"), systemImage: "checkmark.seal")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.bronze)
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
                Text(copy("已在野外见过 \(collection.collectedCount) / \(collection.total) 种", "Seen in the field: \(collection.collectedCount) of \(collection.total)"))
                    .font(AppTheme.display(.headline))
                    .foregroundStyle(AppTheme.ink)
                ProgressView(value: collection.fraction)
                    .tint(AppTheme.bronze)
                if collection.collectedCount == 0 {
                    Text(copy("在笔记里记下一次观察，这只虫就会被点亮。", "Log a sighting in Notes to light up that species here."))
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(collection.orders.filter { $0.collected > 0 }) { order in
                                Text("\(MetalInsectPresentation.orderName(for: order.order, language: language)) \(order.collected)/\(order.total)")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10).padding(.vertical, 5)
                                    .background(AppTheme.bronze.opacity(0.14), in: Capsule())
                                    .foregroundStyle(AppTheme.ink)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityIdentifier("collection-card")
    }
}

/// 「我的观察」：跨物种的时间线，以及按月份合并的季节日历。
struct ObservationJournalScreen: View {
    @Bindable var model: AppModel
    let catalog: MetalInsectCatalog
    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode = .timeline

    enum Mode: Hashable { case timeline, calendar }

    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en, language: model.language) }
    private var collection: ObservationCollection {
        ObservationCollection(sightings: model.sightings.sightings, species: catalog.insects.map { ($0.id, $0.order) })
    }
    private func name(_ id: String) -> String { catalog.insects.first { $0.id == id }?.name ?? id }

    var body: some View {
        NavigationStack {
            let collection = collection
            List {
                Section {
                    Picker(copy("视图", "View"), selection: $mode) {
                        Text(copy("时间线", "Timeline")).tag(Mode.timeline)
                        Text(copy("季节日历", "Seasons")).tag(Mode.calendar)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("journal-mode")
                }
                if collection.timeline.isEmpty {
                    ContentUnavailableView(
                        copy("还没有观察记录", "No sightings yet"),
                        systemImage: "binoculars",
                        description: Text(copy("在笔记里为看到的虫记一次观察，就会出现在这里。", "Log a sighting from Notes and it will appear here."))
                    )
                } else if mode == .timeline {
                    ForEach(collection.timeline) { group in
                        Section(group.month.formatted(.dateTime.year().month(.wide))) {
                            ForEach(group.sightings) { sighting in
                                Button {
                                    open(sighting.speciesID)
                                } label: {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(name(sighting.speciesID))
                                            .font(AppTheme.display(.headline))
                                            .foregroundStyle(AppTheme.ink)
                                        SightingRow(
                                            sighting: sighting,
                                            photoCount: model.fieldPhotos.photos(forSighting: sighting.id).count,
                                            language: model.language
                                        )
                                    }
                                }
                            }
                        }
                    }
                } else {
                    Section(footer: Text(copy("不分年份，把每个月见过的物种放在一起：明年同一时候该去找谁，一目了然。", "Every year combined by month, so you can see who to look for at the same time next year."))) {
                        ForEach(1...12, id: \.self) { month in
                            let ids = collection.speciesByMonth[month] ?? []
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(Calendar.current.monthSymbols[month - 1])
                                        .font(AppTheme.display(.subheadline, weight: .semibold))
                                    Spacer()
                                    Text(copy("\(ids.count) 种", "\(ids.count) species")).font(.caption).foregroundStyle(.secondary)
                                }
                                if !ids.isEmpty {
                                    Text(ids.map(name).sorted().joined(separator: copy("、", ", ")))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .navigationTitle(copy("我的观察", "My sightings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(copy("完成", "Done")) { dismiss() }
                }
            }
        }
    }

    private func open(_ speciesID: String) {
        guard let species = catalog.insects.first(where: { $0.id == speciesID }),
              model.selectSpecies(id: species.id, name: species.name) else { return }
        model.navigate(to: .notes)
        dismiss()
    }
}
