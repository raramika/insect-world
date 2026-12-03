import Foundation

/// 原始资料用拉丁分类键存储；界面按当前目录语言显示可读的目名。
enum MetalInsectPresentation {
    private static let chineseOrderNames = [
        "coleoptera": "鞘翅目", "lepidoptera": "鳞翅目", "hymenoptera": "膜翅目",
        "odonata": "蜻蜓目", "mantodea": "螳螂目", "orthoptera": "直翅目",
        "hemiptera": "半翅目", "diptera": "双翅目", "neuroptera": "脉翅目",
        "dermaptera": "革翅目", "megaloptera": "广翅目", "blattodea": "蜚蠊目",
        "trichoptera": "毛翅目", "phasmatodea": "䗛目"
    ]
    private static let englishOrderNames = [
        "coleoptera": "Coleoptera", "lepidoptera": "Lepidoptera", "hymenoptera": "Hymenoptera",
        "odonata": "Odonata", "mantodea": "Mantodea", "orthoptera": "Orthoptera",
        "hemiptera": "Hemiptera", "diptera": "Diptera", "neuroptera": "Neuroptera",
        "dermaptera": "Dermaptera", "megaloptera": "Megaloptera", "blattodea": "Blattodea",
        "trichoptera": "Trichoptera", "phasmatodea": "Phasmatodea"
    ]
    private static let japaneseOrderNames = [
        "coleoptera": "甲虫目", "lepidoptera": "チョウ目", "hymenoptera": "ハチ目",
        "odonata": "トンボ目", "mantodea": "カマキリ目", "orthoptera": "バッタ目",
        "hemiptera": "カメムシ目", "diptera": "ハエ目", "neuroptera": "アミメカゲロウ目",
        "dermaptera": "ハサミムシ目", "megaloptera": "ヘビトンボ目", "blattodea": "ゴキブリ目",
        "trichoptera": "トビケラ目", "phasmatodea": "ナナフシ目"
    ]
    private static let koreanOrderNames = [
        "coleoptera": "딱정벌레목", "lepidoptera": "나비목", "hymenoptera": "벌목",
        "odonata": "잠자리목", "mantodea": "사마귀목", "orthoptera": "메뚜기목",
        "hemiptera": "노린재목", "diptera": "파리목", "neuroptera": "풀잠자리목",
        "dermaptera": "집게벌레목", "megaloptera": "뱀잠자리목", "blattodea": "바퀴목",
        "trichoptera": "날도래목", "phasmatodea": "대벌레목"
    ]
    private static let arabicOrderNames = [
        "coleoptera": "غمديات الأجنحة", "lepidoptera": "حرشفيات الأجنحة", "hymenoptera": "غشائيات الأجنحة",
        "odonata": "اليعسوبيات", "mantodea": "السرعوفيات", "orthoptera": "مستقيمات الأجنحة",
        "hemiptera": "نصفية الأجنحة", "diptera": "ذوات الجناحين", "neuroptera": "شبكيات الأجنحة",
        "dermaptera": "جلديات الأجنحة", "megaloptera": "كبيرات الأجنحة", "blattodea": "الصرصوريات",
        "trichoptera": "شعريات الأجنحة", "phasmatodea": "العصويات"
    ]

    private static let expansionOrderNames: [String: [MetalInsectCatalog.Language: String]] = [
            "ephemeroptera": [.zh: "蜉蝣目", .zhHant: "蜉蝣目", .en: "Ephemeroptera", .ja: "カゲロウ目", .ko: "하루살이목", .es: "Efemerópteros", .ar: "ذباب مايو"],
            "zygentoma": [.zh: "衣鱼目", .zhHant: "衣魚目", .en: "Zygentoma", .ja: "シミ目", .ko: "좀목", .es: "Zigentomos", .ar: "عديمات الأجنحة"],
            "thysanoptera": [.zh: "缨翅目", .zhHant: "纓翅目", .en: "Thysanoptera", .ja: "アザミウマ目", .ko: "총채벌레목", .es: "Tisanópteros", .ar: "هدبيات الأجنحة"]
    ]

    static func orderName(for key: String, language: MetalInsectCatalog.Language = .preferred) -> String {
        if let name = expansionOrderNames[key]?[language] { return name }
        if language == .ja { return japaneseOrderNames[key] ?? key.capitalized }
        if language == .ko { return koreanOrderNames[key] ?? key.capitalized }
        if language == .ar { return arabicOrderNames[key] ?? key.capitalized }
        let english = englishOrderNames[key] ?? key.capitalized
        let chinese = chineseOrderNames[key] ?? key.capitalized
        return AppStrings.text(chinese, english, language: language.appLanguage)
    }
}
