import Foundation

/// 野外检索表：「这是什么虫？」。
///
/// 不是死板的二分检索：每一步挑一个最能把剩余候选分开的问题，只列出候选里真实存在的
/// 答案，任何一题都可以「看不清，跳过」。候选缩到 3 种以内、或已经没有能再区分的问题时
/// 给出结果。全部离线，靠的是 FieldKeyTraits.swift 里 63 种的肉眼可见特征。
struct FieldKey: Equatable {
    enum Question: String, CaseIterable, Identifiable {
        case wings, size, antenna, mouth, special
        var id: String { rawValue }
    }

    struct Traits: Equatable {
        let wings: Set<String>
        let size: Set<String>
        let antenna: Set<String>
        let mouth: Set<String>
        let special: Set<String>

        func values(for question: Question) -> Set<String> {
            switch question {
            case .wings: wings
            case .size: size
            case .antenna: antenna
            case .mouth: mouth
            case .special: special
            }
        }
    }

    /// 候选缩到这个数以内就给出结果
    static let resultThreshold = 3

    /// 每个问题的答案展示顺序
    static let answerOrder: [Question: [String]] = [
        .wings: ["hard", "scaly", "membranous", "onePair", "leathery", "fringed", "none"],
        .size: ["tiny", "small", "medium", "large"],
        .antenna: ["filiform", "clubbed", "lamellate", "elbowed", "serrate", "feathery", "bristle"],
        .mouth: ["chewing", "siphon", "piercing", "sponging"],
        .special: [
            "warning", "metallic", "horns", "bigMandibles", "raptorial", "jumping", "waspWaist", "furry",
            "aquatic", "longAntennae", "longSnout", "longLegs", "bigEyes", "mimicry", "tailForceps",
            "domed", "spots", "shortCovers", "slender", "lacyWings", "digging", "glows", "tails",
            "uprightWings", "silverBody", "fringedWings", "bandedAntennae", "breathingSiphon", "pronotumM",
            "eyespots", "softBody", "sprays", "allBlack",
        ],
    ]

    private(set) var answers: [Question: String] = [:]
    private(set) var skipped: Set<Question> = []
    /// 作答顺序，供撤销
    private(set) var history: [Question] = []

    let speciesIDs: [String]

    init(speciesIDs: [String]) {
        self.speciesIDs = speciesIDs.filter { Self.traits[$0] != nil }
    }

    /// 当前仍可能的物种，保持图鉴里的顺序
    var candidates: [String] {
        speciesIDs.filter { id in
            guard let traits = Self.traits[id] else { return false }
            return answers.allSatisfy { question, answer in
                let values = traits.values(for: question)
                return values.isEmpty || values.contains(answer)
            }
        }
    }

    /// 下一个要问的问题；nil 表示该给结果了
    var nextQuestion: Question? {
        let candidates = candidates
        guard candidates.count > Self.resultThreshold else { return nil }
        var best: (question: Question, expected: Double)?
        for question in Question.allCases where answers[question] == nil && !skipped.contains(question) {
            let counts = optionCounts(for: question, among: candidates)
            guard counts.count > 1 || (counts.first?.count ?? candidates.count) < candidates.count else { continue }
            let total = Double(counts.reduce(0) { $0 + $1.count })
            guard total > 0 else { continue }
            // 期望剩余候选数：按各答案被选中的可能性加权
            let expected = counts.reduce(0.0) { $0 + Double($1.count * $1.count) } / total
            guard expected < Double(candidates.count) else { continue }
            if best == nil || expected < best!.expected { best = (question, expected) }
        }
        return best?.question
    }

    /// 某个问题在当前候选里实际出现的答案
    func options(for question: Question) -> [String] {
        optionCounts(for: question, among: candidates).map(\.answer)
    }

    var isFinished: Bool { nextQuestion == nil }

    mutating func answer(_ question: Question, with value: String) {
        answers[question] = value
        history.append(question)
    }

    mutating func skip(_ question: Question) {
        skipped.insert(question)
        history.append(question)
    }

    mutating func undo() {
        guard let last = history.popLast() else { return }
        answers[last] = nil
        skipped.remove(last)
    }

    mutating func reset() {
        answers = [:]
        skipped = []
        history = []
    }

    private func optionCounts(for question: Question, among candidates: [String]) -> [(answer: String, count: Int)] {
        let order = Self.answerOrder[question] ?? []
        return order.compactMap { answer in
            let count = candidates.filter { id in
                let values = Self.traits[id]?.values(for: question) ?? []
                return values.isEmpty || values.contains(answer)
            }.count
            // 只有「对它一律放行」的物种命中的答案不算真实存在
            let real = candidates.contains { Self.traits[$0]?.values(for: question).contains(answer) == true }
            return real ? (answer, count) : nil
        }
    }
}

/// 检索表的文案。问题与答案都写成普通人肉眼能判断的说法，不用术语。
enum FieldKeyText {
    static func title(_ question: FieldKey.Question, language: AppLanguage) -> String {
        let copy: (String, String) -> String = { AppStrings.text($0, $1, language: language) }
        return switch question {
        case .wings: copy("它的翅膀是什么样的？", "What are its wings like?")
        case .size: copy("整体有多大？（算上张开的翅膀）", "How big is it overall? (including open wings)")
        case .antenna: copy("触角是什么形状？", "What shape are the antennae?")
        case .mouth: copy("嘴是什么样的？", "What is its mouth like?")
        case .special: copy("最显眼的特征是什么？", "What stands out most?")
        }
    }

    static func answer(_ question: FieldKey.Question, _ value: String, language: AppLanguage) -> String {
        let copy: (String, String) -> String = { AppStrings.text($0, $1, language: language) }
        switch (question, value) {
        case (.wings, "none"): return copy("看不到翅膀", "No visible wings")
        case (.wings, "onePair"): return copy("只有一对透明的翅", "Only one pair of clear wings")
        case (.wings, "hard"): return copy("前翅变成硬壳，盖住后背", "Hard wing covers over the back")
        case (.wings, "scaly"): return copy("翅上有鳞粉或细毛，常带花纹", "Wings with scales or fine hairs, often patterned")
        case (.wings, "membranous"): return copy("两对透明、有翅脉的膜翅", "Two pairs of clear, veined wings")
        case (.wings, "fringed"): return copy("狭长、边缘有长毛的翅", "Narrow wings fringed with long hairs")
        case (.wings, "leathery"): return copy("前翅像皮革或硬纸", "Leathery or parchment-like front wings")
        case (.size, "tiny"): return copy("不到 1 厘米", "Under 1 cm")
        case (.size, "small"): return copy("1～3 厘米", "1–3 cm")
        case (.size, "medium"): return copy("3～6 厘米", "3–6 cm")
        case (.size, "large"): return copy("超过 6 厘米", "Over 6 cm")
        case (.antenna, "filiform"): return copy("细长如线", "Thin and thread-like")
        case (.antenna, "clubbed"): return copy("末端膨大成棒或小锤", "Thickened into a club at the tip")
        case (.antenna, "lamellate"): return copy("末端是几片能张开的小叶片", "A fan of small plates at the tip")
        case (.antenna, "elbowed"): return copy("中间折成膝盖状", "Bent like an elbow")
        case (.antenna, "serrate"): return copy("像锯齿", "Saw-toothed")
        case (.antenna, "feathery"): return copy("像羽毛", "Feathery")
        case (.antenna, "bristle"): return copy("很短，像一根短刺", "Very short, like a bristle")
        case (.mouth, "chewing"): return copy("一对能咬东西的颚", "Jaws for biting and chewing")
        case (.mouth, "siphon"): return copy("卷起来的长吸管", "A coiled drinking tube")
        case (.mouth, "piercing"): return copy("像针一样的尖喙", "A needle-like beak")
        case (.mouth, "sponging"): return copy("像海绵垫的舔嘴", "A spongy pad for lapping")
        case (.special, "allBlack"): return copy("通体黑色，没有光泽", "Dull black all over")
        case (.special, "aquatic"): return copy("生活在水里或水面上", "Lives in or on water")
        case (.special, "bigEyes"): return copy("一对大复眼几乎占满头部", "Huge eyes covering most of the head")
        case (.special, "bigMandibles"): return copy("头前一对巨大的颚", "Huge jaws at the front of the head")
        case (.special, "digging"): return copy("前足宽扁，像小铲子", "Shovel-like front legs for digging")
        case (.special, "domed"): return copy("身体圆鼓，像半个球", "Round, domed body")
        case (.special, "eyespots"): return copy("翅上有像眼睛的圆斑", "Eye-like spots on the wings")
        case (.special, "furry"): return copy("浑身毛茸茸", "Fuzzy or hairy all over")
        case (.special, "glows"): return copy("尾部会发光", "The tail end glows")
        case (.special, "horns"): return copy("头上或胸前长着角", "Horns on the head or thorax")
        case (.special, "jumping"): return copy("后腿粗壮，很会跳", "Thick hind legs for jumping")
        case (.special, "lacyWings"): return copy("翅脉像细密的网", "Wings with lace-like veins")
        case (.special, "longAntennae"): return copy("触角比身体还长", "Antennae longer than the body")
        case (.special, "longLegs"): return copy("腿特别细长", "Very long, thin legs")
        case (.special, "longSnout"): return copy("头前伸出长长的喙或吸管", "A long snout or tube at the front")
        case (.special, "metallic"): return copy("带金属光泽", "A metallic sheen")
        case (.special, "mimicry"): return copy("长得像树叶、花朵或树枝", "Looks like a leaf, flower or twig")
        case (.special, "raptorial"): return copy("前足像镰刀，用来抓猎物", "Sickle-like front legs for grabbing prey")
        case (.special, "shortCovers"): return copy("硬壳很短，露出肚子", "Short wing covers that leave the belly bare")
        case (.special, "slender"): return copy("身体细长", "A long, slender body")
        case (.special, "softBody"): return copy("身体偏软，头部发红", "A soft body with a reddish head")
        case (.special, "spots"): return copy("硬壳上有白色或金色斑点", "White or gold spots on the wing covers")
        case (.special, "sprays"): return copy("受惊时从尾部喷出一股热气", "Sprays a hot puff from the rear when disturbed")
        case (.special, "tailForceps"): return copy("尾端有一对钳子或两根尾须", "Pincers or two filaments at the rear")
        case (.special, "tails"): return copy("后翅拖着两条“尾巴”", "Tail-like streamers on the hind wings")
        case (.special, "uprightWings"): return copy("前翅竖立，腹端有长尾丝", "Upright forewings and long abdominal filaments")
        case (.special, "silverBody"): return copy("银灰扁身，有三根尾丝", "Flat silvery body with three tail filaments")
        case (.special, "pronotumM"): return copy("浅色前胸上有深色 M 形纹", "A dark M on the pale pronotum")
        case (.special, "bandedAntennae"): return copy("触角末端有浅色环带", "Pale bands near the antenna tips")
        case (.special, "breathingSiphon"): return copy("腹端伸出细长呼吸管", "A slender breathing tube at the rear")
        case (.special, "fringedWings"): return copy("狭长翅的边缘有缨毛", "Narrow wings with a fringe of hairs")
        case (.special, "warning"): return copy("红、橙或黄配黑的醒目配色", "Bold red, orange or yellow with black")
        case (.special, "waspWaist"): return copy("胸和肚子之间有一段细腰", "A narrow waist between thorax and abdomen")
        default: return value
        }
    }
}
