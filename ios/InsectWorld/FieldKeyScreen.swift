import SwiftUI

/// 「这是什么虫？」—— 野外检索表的界面。逻辑见 FieldKey。
struct FieldKeyScreen: View {
    @Bindable var model: AppModel
    let catalog: MetalInsectCatalog
    /// 作答进度在 model.fieldKey 里：iPhone Duo 折叠/展开重建视图树后，重新弹出的检索表接着答。
    /// 关闭（完成、选中结果）时置 nil，下次打开从头开始。
    private var key: FieldKey {
        get { model.fieldKey ?? FieldKey(speciesIDs: catalog.insects.map(\.id)) }
        nonmutating set { model.fieldKey = newValue }
    }

    init(model: AppModel, catalog: MetalInsectCatalog) {
        self.model = model
        self.catalog = catalog
    }

    private var language: AppLanguage { catalog.language.appLanguage }
    private func copy(_ zh: String, _ en: String) -> String { AppStrings.text(zh, en, language: language) }
    private func species(_ id: String) -> MetalInsectCatalog.Species? { catalog.insects.first { $0.id == id } }

    var body: some View {
        NavigationStack {
            let candidates = key.candidates
            List {
                if !key.history.isEmpty {
                    Section {
                        ForEach(key.history, id: \.self) { question in
                            HStack(alignment: .firstTextBaseline) {
                                Text(FieldKeyText.title(question, language: language))
                                    .font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Text(key.answers[question].map { FieldKeyText.answer(question, $0, language: language) } ?? copy("跳过", "Skipped"))
                                    .font(.caption.weight(.semibold))
                                    .multilineTextAlignment(.trailing)
                            }
                        }
                        HStack {
                            Button(copy("上一步", "Back")) { withAnimation { key.undo() } }
                                .accessibilityIdentifier("key-undo")
                            Spacer()
                            Button(copy("重新开始", "Start over"), role: .destructive) { withAnimation { key.reset() } }
                                .accessibilityIdentifier("key-reset")
                        }
                        .buttonStyle(.borderless)
                    } header: {
                        Text(copy("已回答", "Your answers"))
                    }
                }

                if let question = key.nextQuestion {
                    Section {
                        ForEach(key.options(for: question), id: \.self) { option in
                            Button {
                                withAnimation { key.answer(question, with: option) }
                            } label: {
                                Text(FieldKeyText.answer(question, option, language: language))
                                    .foregroundStyle(AppTheme.ink)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .accessibilityIdentifier("key-option-\(option)")
                        }
                        Button {
                            withAnimation { key.skip(question) }
                        } label: {
                            Label(copy("看不清，跳过", "Not sure, skip"), systemImage: "forward")
                        }
                        .accessibilityIdentifier("key-skip")
                    } header: {
                        Text(FieldKeyText.title(question, language: language))
                            .font(AppTheme.display(.headline))
                            .foregroundStyle(AppTheme.ink)
                            .textCase(nil)
                            .accessibilityIdentifier("key-question")
                    } footer: {
                        Text(copy("还剩 \(candidates.count) 种可能", "\(candidates.count) possibilities left"))
                    }
                }

                Section {
                    if candidates.isEmpty {
                        Text(copy("没有完全符合的标本。试试「上一步」，把拿不准的题改成跳过。", "Nothing matches every answer. Try Back and skip a question you weren’t sure about."))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    ForEach(candidates, id: \.self) { id in
                        if let species = species(id) {
                            Button { open(species) } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(species.name).font(AppTheme.display(.headline)).foregroundStyle(AppTheme.ink)
                                        Text(species.latin).font(AppTheme.scientific()).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if !model.purchases.canOpen(speciesID: species.id) {
                                        Image(systemName: "lock.fill").foregroundStyle(AppTheme.bronze)
                                            .accessibilityLabel(copy("完整图鉴", "Full catalog"))
                                    }
                                    Image(systemName: "cube.transparent").foregroundStyle(AppTheme.bronze)
                                }
                            }
                            .accessibilityIdentifier("key-candidate-\(species.id)")
                        }
                    }
                } header: {
                    Text(key.isFinished ? copy("最可能是", "Most likely") : copy("还可能是", "Still possible"))
                } footer: {
                    if key.isFinished && !candidates.isEmpty {
                        Text(copy("点一下在 3D 观察台里对照细节。检索只覆盖本图鉴收录的 63 种。", "Tap one to compare details in 3D. The key only covers the 63 species in this catalog."))
                    }
                }
            }
            .navigationTitle(copy("这是什么虫？", "What insect is this?"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(copy("完成", "Done")) { model.closeFieldKey() }
                        .accessibilityIdentifier("key-done")
                }
            }
        }
    }

    private func open(_ species: MetalInsectCatalog.Species) {
        model.closeFieldKey()
        // 付费标本会在 selectSpecies 里弹出付费墙；先关掉检索表，免得两个 sheet 打架
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            if model.selectSpecies(id: species.id, name: species.name) {
                model.navigate(to: .explore)
            }
        }
    }
}
