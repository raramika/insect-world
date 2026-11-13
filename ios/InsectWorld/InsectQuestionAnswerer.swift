import Foundation

/// 在设备端从随包图鉴中检索证据并生成离线回答；在线 AI 不可用时用于即时兜底。
struct InsectQuestionAnswerer {
    struct Answer: Identifiable, Equatable {
        let question: String
        let species: MetalInsectCatalog.Species
        let text: String
        let sources: [String]

        var id: String { "\(species.id)-\(question)" }
    }

    let catalog: MetalInsectCatalog

    init(catalog: MetalInsectCatalog = .load()) {
        self.catalog = catalog
    }

    func answer(to question: String) -> Answer? {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return nil }
        let retrieval = retrievalQuestion(question)
        let knownSpecies = retrieval.speciesID.flatMap { id in catalog.insects.first(where: { $0.id == id }) }
        guard let species = knownSpecies ?? bestSpecies(for: retrieval.text) else { return nil }

        return answer(to: question, for: species)
    }

    /// 为用户明确选择的标本生成回答。用于“它吃什么”等不含物种名的问题，
    /// 仍然只组合该标本随包资料中的证据。
    func answer(to question: String, for species: MetalInsectCatalog.Species) -> Answer? {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return nil }

        let guide = catalog.guides[species.id]
        let response = responseParts(for: retrievalQuestion(question).text, species: species, guide: guide)
        return Answer(question: question, species: species, text: response.text, sources: response.sources)
    }

    /// Translated starter prompts retain their original query intent when the
    /// corresponding catalog content falls back to English.
    private func retrievalQuestion(_ question: String) -> (text: String, speciesID: String?) {
        guard catalog.language == .en else { return (question, nil) }
        let starters = [
            ("帝王蝶迁徙到哪里？", "Where does the monarch butterfly migrate?", "monarch-butterfly"),
            ("大蚊会叮人吸血吗？", "Do crane flies bite or drink blood?", "crane-fly"),
            ("熊蜂为什么会声波授粉？", "Why do bumblebees buzz-pollinate?", "bumblebee"),
            ("怎么认出德国小蠊？", "How can I identify a German cockroach?", "cockroach")
        ]
        let normalized = normalize(question)
        for (zh, english, speciesID) in starters {
            let variants = [english] + [AppLanguage.fr, .de].map {
                AppStrings.text(zh, english, language: $0)
            }
            if variants.contains(where: { normalize($0) == normalized }) {
                return (english, speciesID)
            }
        }
        return (question, nil)
    }

    private func bestSpecies(for question: String) -> MetalInsectCatalog.Species? {
        let normalized = normalize(question)
        let terms = queryTerms(from: normalized)
        return catalog.insects.max { lhs, rhs in
            score(for: lhs, normalizedQuestion: normalized, terms: terms) < score(for: rhs, normalizedQuestion: normalized, terms: terms)
        }.flatMap { candidate in
            score(for: candidate, normalizedQuestion: normalized, terms: terms) > 0 ? candidate : nil
        }
    }

    private func score(for species: MetalInsectCatalog.Species, normalizedQuestion: String, terms: [String]) -> Int {
        let pinyin = species.pinyin ?? ""
        let identity = normalize("\(species.name) \(pinyin) \(species.latin)")
        var score = 0
        let normalizedName = normalize(species.name)
        let normalizedLatin = normalize(species.latin)
        let normalizedPinyin = normalize(pinyin)
        if !normalizedName.isEmpty, normalizedQuestion.contains(normalizedName) { score += 80 }
        if (!normalizedLatin.isEmpty && normalizedQuestion.contains(normalizedLatin))
            || (!normalizedPinyin.isEmpty && normalizedQuestion.contains(normalizedPinyin)) { score += 60 }

        let guide = catalog.guides[species.id]
        let knowledge = normalize([
            species.summary, species.ecology, species.trivia, species.metamorphosis, species.range, species.status,
            species.facts.map { "\($0.key) \($0.value)" }.joined(separator: " "),
            species.hotspots.map { "\($0.label) \($0.note)" }.joined(separator: " "),
            guide?.lesson.map { "\($0.title) \($0.body)" }.joined(separator: " ") ?? "",
            guide.map { "\($0.motion.title) \($0.motion.body) \($0.habitat.title) \($0.habitat.body)" } ?? ""
        ].joined(separator: " "))

        for term in terms where term.count >= 2 {
            if identity.contains(term) { score += 12 }
            if knowledge.contains(term) { score += term.count >= 3 ? 5 : 3 }
        }
        return score
    }

    private func responseParts(
        for question: String,
        species: MetalInsectCatalog.Species,
        guide: MetalInsectCatalog.Guide?
    ) -> (text: String, sources: [String]) {
        // The online service understands each supported language. Offline fallback remains fully
        // localised too, prioritising a reliable catalogue-grounded overview over a brittle
        // keyword parser trained only for Chinese and English.
        if catalog.language != .zh && catalog.language != .en {
            let sources = [guide?.lesson.first?.title, guide?.habitat.title].compactMap { $0 }
            return ("\(species.summary)\n\n\(species.ecology)", sources)
        }
        let normalized = normalize(question)
        let separator = catalog.language == .en ? ": " : "："
        let fullStop = catalog.language == .en ? "." : "。"
        if let quiz = guide?.quiz.first(where: { normalized.contains(normalize($0.question)) }) {
            return (catalog.language == .en ? "The key point is: \(quiz.explain)" : "这题的关键是：\(quiz.explain)", [catalog.language == .en ? "Quick quiz" : "快速测验"])
        }
        if includes(normalized, catalog.language == .en ? ["where", "range", "habitat", "live", "winter"] : ["哪里", "分布", "栖息", "住", "越冬"]) {
            let habitat = guide.map { "\($0.habitat.title)\(separator)\($0.habitat.body)" } ?? ""
            return (sentences(species.range, habitat, fullStop: fullStop), catalog.language == .en ? ["Range", "Habitat and ecology"] : ["分布范围", "栖境与生态"])
        }
        if includes(normalized, catalog.language == .en ? ["migrat", "navigat", "flight", "fly"] : ["迁徙", "导航", "飞", "飞行"]) {
            let navigation = species.facts.first(where: { catalog.language == .en ? $0.key.localizedCaseInsensitiveContains("navigation") || $0.key.localizedCaseInsensitiveContains("flight") : $0.key.contains("导航") || $0.key.contains("飞") })?.value
            let motion = guide.map { "\($0.motion.title)\(separator)\($0.motion.body)" } ?? ""
            return ("\(species.summary)\(navigation.map { " \($0)\(fullStop)" } ?? "") \(motion)", catalog.language == .en ? ["Overview", "Morphology facts", "Motion study"] : ["概览", "形态事实", "动态演示"])
        }
        if includes(normalized, catalog.language == .en ? ["eat", "food", "diet", "feed"] : ["吃", "食", "食物", "取食", "食性"]) {
            let food = species.facts.first(where: { catalog.language == .en ? $0.key.localizedCaseInsensitiveContains("diet") : $0.key.contains("食") })?.value ?? species.ecology
            let text = catalog.language == .en ? "\(species.name)'s feeding clues: \(food). \(species.ecology)" : "\(species.name) 的取食线索是：\(food)。\(species.ecology)"
            return (text, catalog.language == .en ? ["Morphology facts", "Ecological role"] : ["形态事实", "生态角色"])
        }
        if includes(normalized, catalog.language == .en ? ["how", "identify", "recognize", "feature", "difference"] : ["怎么", "如何", "区别", "识别", "认出", "特征"]) {
            let markers = species.hotspots.prefix(2).map { "\($0.label)：\($0.note)" }.joined(separator: " ")
            let text = catalog.language == .en ? "To identify \(species.name), look first at these parts: \(markers) \(species.summary)" : "识别 \(species.name) 时，可先看这些部位：\(markers) \(species.summary)"
            return (text, catalog.language == .en ? ["Inspectable parts", "Overview"] : ["可点选部位", "概览"])
        }
        if includes(normalized, catalog.language == .en ? ["life cycle", "lifecycle", "develop", "metamorph", "larva"] : ["生命周期", "发育", "变态", "幼虫", "一生"]) {
            let text = catalog.language == .en ? "\(species.metamorphosis). Its life cycle is: \(species.lifecycle.joined(separator: " → "))." : "\(species.metamorphosis)。生命周期依次是：\(species.lifecycle.joined(separator: " → "))。"
            return (text, [catalog.language == .en ? "Life cycle" : "生命周期"])
        }
        return ("\(species.summary) \(species.ecology)", catalog.language == .en ? ["Overview", "Ecological role"] : ["概览", "生态角色"])
    }

    /// 两句拼接：前一句已有句末标点就不再补；英文句号后补空格，避免 "Peninsula.From"。
    private func sentences(_ first: String, _ second: String, fullStop: String) -> String {
        guard !second.isEmpty else { return first }
        let ended = first.last.map { ".。!！?？".contains($0) } ?? true
        let joiner = catalog.language == .en ? (ended ? " " : "\(fullStop) ") : (ended ? "" : fullStop)
        return first + joiner + second
    }

    private func includes(_ text: String, _ terms: [String]) -> Bool {
        terms.contains { text.contains($0) }
    }

    private func queryTerms(from text: String) -> [String] {
        let words = text.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        let chinese = Array(text).filter { $0.unicodeScalars.allSatisfy { (0x4E00...0x9FFF).contains($0.value) } }
        let bigrams = chinese.indices.dropLast().map { String(chinese[$0...chinese.index(after: $0)]) }
        return Array(Set(words + bigrams)).filter { $0.count >= 2 }
    }

    private func normalize(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: catalog.language == .en ? "en_US" : "zh_Hans"))
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
    }
}
