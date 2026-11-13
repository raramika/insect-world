import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case zhHans
    case zhHant
    case en
    case fr
    case de
    case ja
    case ko
    case es
    case ar

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: AppStrings.text("跟随系统", "System")
        case .zhHans: "简体中文"
        case .zhHant: "繁體中文"
        case .en: "English"
        case .fr: "Français"
        case .de: "Deutsch"
        case .ja: "日本語"
        case .ko: "한국어"
        case .es: "Español"
        case .ar: "العربية"
        }
    }

    var resolved: AppLanguage {
        guard self == .system else { return self }
        return Self.resolve(preferredLanguages: Locale.preferredLanguages)
    }

    static func resolve(preferredLanguages: [String]) -> AppLanguage {
        for value in preferredLanguages {
            let identifier = value.lowercased().replacingOccurrences(of: "_", with: "-")
            if identifier.hasPrefix("zh-hant") || identifier.hasPrefix("zh-tw") || identifier.hasPrefix("zh-hk") || identifier.hasPrefix("zh-mo") { return .zhHant }
            if identifier.hasPrefix("zh") { return .zhHans }
            if identifier.hasPrefix("en") { return .en }
            if identifier.hasPrefix("fr") { return .fr }
            if identifier.hasPrefix("de") { return .de }
            if identifier.hasPrefix("ja") { return .ja }
            if identifier.hasPrefix("ko") { return .ko }
            if identifier.hasPrefix("es") { return .es }
            if identifier.hasPrefix("ar") { return .ar }
        }
        return .en
    }

    var usesChineseCatalog: Bool {
        switch resolved {
        case .zhHans, .zhHant: true
        default: false
        }
    }

    var isRightToLeft: Bool { resolved == .ar }
}

/// 语言偏好由 AppModel 持久化；所有原生界面都从这里取文案，便于逐步扩充语言包。
enum AppStrings {
    private static let languageKey = "interfaceLanguage"

    static var language: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: languageKey) ?? "") ?? .system
    }

    static func setLanguage(_ language: AppLanguage) {
        UserDefaults.standard.set(language.rawValue, forKey: languageKey)
    }

    static var isEnglish: Bool { !language.resolved.usesChineseCatalog }

    static func text(_ zh: String, _ en: String) -> String {
        text(zh, en, language: language)
    }

    static func text(_ zh: String, _ en: String, language: AppLanguage) -> String {
        switch language.resolved {
        case .zhHans: zh
        case .zhHant: traditional(zh)
        case .en: en
        case .fr: translated(zh, language: .fr) ?? en
        case .de: translated(zh, language: .de) ?? en
        case .ja: translated(zh, language: .ja) ?? en
        case .ko: translated(zh, language: .ko) ?? en
        case .es: translated(zh, language: .es) ?? en
        case .ar: translated(zh, language: .ar) ?? en
        case .system: en
        }
    }

    private static func traditional(_ string: String) -> String {
        if let curated = traditionalOverrides[string] {
            return curated
        }
        let mutable = NSMutableString(string: string)
        CFStringTransform(mutable, nil, "Hans-Hant" as CFString, false)
        return mutable as String
    }

    // 常用界面词采用台港用户更熟悉的写法；其余文案保留系统简繁转换回退。
    private static let traditionalOverrides: [String: String] = [
        "昆虫世界": "昆蟲世界", "探索": "探索", "图鉴": "圖鑑", "问答": "問答", "讲解": "講解", "笔记": "筆記",
        "观察室": "觀察室", "随机发现": "隨機發現", "关于昆虫世界": "關於昆蟲世界", "关于": "關於",
        "博物馆之夜": "博物館之夜", "纸感图鉴": "紙感圖鑑", "三维标本": "三維標本", "标本操作": "標本操作",
        "收藏标本": "收藏標本", "取消收藏": "取消收藏", "问虫": "問蟲", "分享": "分享",
        "图鉴资源不可用": "圖鑑資源無法使用", "搜索中文名、学名或拼音": "搜尋中文名、學名或拼音",
        "按目筛选": "依目篩選", "全部": "全部", "仅看收藏标本": "僅看收藏標本", "仅看有笔记的标本": "僅看有筆記的標本",
        "沉浸式讲解": "沉浸式講解", "逐步观察": "逐步觀察", "快速测验": "快速測驗",
        "田野笔记": "田野筆記", "学习足迹": "學習足跡", "添加观察照片": "新增觀察照片", "问虫 AI": "問蟲 AI",
        "把好奇心交给图鉴": "把好奇心交給圖鑑", "提问": "提問", "资料来源": "資料來源", "从这些问题开始": "從這些問題開始",
        "语言": "語言", "跟随系统": "跟隨系統", "在线 AI 讲解": "線上 AI 講解"
    ]

    private static func translated(_ zh: String, language: AppLanguage) -> String? {
        let dictionary = translations[language] ?? [:]
        let bundleDictionary = bundledTranslations[language] ?? [:]
        if let exact = dictionary[zh] ?? bundleDictionary[zh] {
            return exact
        }

        // Generated language bundles keep the Swift interpolation expression as the
        // key (for example, "未找到 \\(query)"). At runtime the expression has
        // already been resolved, so match its surrounding text and reinsert the
        // captured values into the translated template.
        // 取字面文字最长的那个模板：宽泛的 "\\(n) 种" 也能匹配 "已在野外见过 0 / 63 种"，
        // 字典遍历顺序又不固定，先匹配先赢时会把中文前半截原样留在日文界面里。
        var best: (literalLength: Int, text: String)?
        for (template, value) in dictionary.merging(bundleDictionary, uniquingKeysWith: { current, _ in current }) where template.contains("\\(") {
            guard let resolved = resolveInterpolation(template: template, translation: value, runtime: zh) else { continue }
            let literalLength = literalCharacterCount(template)
            if best == nil || literalLength > best!.literalLength {
                best = (literalLength, resolved)
            }
        }
        return best?.text
    }

    /// 模板里除插值占位符以外的字符数，用来衡量模板有多具体。
    static func literalCharacterCount(_ template: String) -> Int {
        let literal = NSMutableString(string: template)
        for range in interpolationRanges(in: template).reversed() {
            literal.deleteCharacters(in: range)
        }
        return (literal as String).count
    }

    private static func interpolationRanges(in template: String) -> [NSRange] {
        let units = Array(template.utf16)
        var ranges: [NSRange] = []
        var cursor = 0
        while cursor + 1 < units.count {
            guard units[cursor] == 92, units[cursor + 1] == 40 else {
                cursor += 1
                continue
            }
            let start = cursor
            var end = cursor + 2
            var depth = 1
            var quoted = false
            var escaped = false
            while end < units.count, depth > 0 {
                let unit = units[end]
                if quoted {
                    if escaped { escaped = false }
                    else if unit == 92 { escaped = true }
                    else if unit == 34 { quoted = false }
                } else if unit == 34 {
                    quoted = true
                } else if unit == 40 {
                    depth += 1
                } else if unit == 41 {
                    depth -= 1
                }
                end += 1
            }
            if depth == 0 {
                ranges.append(NSRange(location: start, length: end - start))
                cursor = end
            } else {
                cursor = start + 2
            }
        }
        return ranges
    }

    private static func resolveInterpolation(template: String, translation: String, runtime: String) -> String? {
        // 语言包的键是 Swift 源码里的插值表达式原文：一个反斜杠加括号，如 "版本 \\(version)"。
        // 原先这里与上面的 contains 都按两个反斜杠匹配，于是所有带插值的文案在
        // 日/韩/西/阿语下一律回退成英文。
        // Calls such as \(store.photos(for: id).count) contain nested parentheses.
        let templatePlaceholders = interpolationRanges(in: template)
        guard !templatePlaceholders.isEmpty else { return nil }

        let templateNSString = template as NSString
        var expression = "^"
        var cursor = 0
        for placeholder in templatePlaceholders {
            expression += NSRegularExpression.escapedPattern(
                for: templateNSString.substring(with: NSRange(location: cursor, length: placeholder.location - cursor))
            )
            expression += "(.*?)"
            cursor = placeholder.location + placeholder.length
        }
        expression += NSRegularExpression.escapedPattern(
            for: templateNSString.substring(from: cursor)
        ) + "$"

        guard let captureRegex = try? NSRegularExpression(pattern: expression),
              let captured = captureRegex.firstMatch(in: runtime, range: NSRange(runtime.startIndex..., in: runtime)) else {
            return nil
        }

        let translationPlaceholders = interpolationRanges(in: translation)
        guard translationPlaceholders.count == templatePlaceholders.count else { return nil }
        let translationNSString = translation as NSString
        let runtimeNSString = runtime as NSString
        var output = ""
        cursor = 0
        for (index, placeholder) in translationPlaceholders.enumerated() {
            output += translationNSString.substring(with: NSRange(location: cursor, length: placeholder.location - cursor))
            output += runtimeNSString.substring(with: captured.range(at: index + 1))
            cursor = placeholder.location + placeholder.length
        }
        output += translationNSString.substring(from: cursor)
        return output
    }

    private static let bundledTranslations: [AppLanguage: [String: String]] = {
        let languages: [AppLanguage] = [.zhHant, .ja, .ko, .es, .ar, .fr, .de]
        return Dictionary(uniqueKeysWithValues: languages.compactMap { language in
            let url = Bundle.main.url(forResource: "ui.\(language.rawValue)", withExtension: "json")
                ?? Bundle.main.url(forResource: "ui.\(language.rawValue)", withExtension: "json", subdirectory: "Localization")
            guard let url,
                  let data = try? Data(contentsOf: url),
                  let strings = try? JSONDecoder().decode([String: String].self, from: data) else {
                return nil
            }
            return (language, strings)
        })
    }()

    // Common navigational and learning vocabulary is deliberately curated rather than machine-translated.
    // Less frequent strings use the English catalog fallback until their language packs are expanded.
    private static let translations: [AppLanguage: [String: String]] = [
        .ja: [
            "昆虫世界": "昆虫ワールド", "探索": "観察", "图鉴": "図鑑", "问答": "質問", "讲解": "学ぶ", "笔记": "ノート",
            "观察室": "観察室", "随机发现": "ランダム発見", "关于昆虫世界": "昆虫ワールドについて", "关于": "このアプリについて",
            "博物馆之夜": "博物館ナイト", "纸感图鉴": "ペーパー図鑑", "三维标本": "3D標本", "标本操作": "標本操作",
            "收藏标本": "標本をお気に入りに追加", "取消收藏": "お気に入りを解除", "问虫": "昆虫に聞く", "分享": "共有",
            "图鉴资源不可用": "図鑑の資料を利用できません", "搜索中文名、学名或拼音": "和名・学名で検索",
            "按目筛选": "目で絞り込む", "全部": "すべて", "仅看收藏标本": "お気に入りのみ", "仅看有笔记的标本": "ノート付きのみ",
            "沉浸式讲解": "没入型レッスン", "逐步观察": "ステップ観察", "快速测验": "クイッククイズ",
            "田野笔记": "フィールドノート", "学习足迹": "学習の記録", "添加观察照片": "観察写真を追加", "问虫 AI": "昆虫AI質問",
            "把好奇心交给图鉴": "好奇心を図鑑へ", "提问": "質問する", "资料来源": "情報源", "从这些问题开始": "質問のヒント",
            "语言": "言語", "跟随系统": "システム設定に従う", "在线 AI 讲解": "オンラインAI解説",
            "帝王蝶迁徙到哪里？": "オオカバマダラはどこへ渡りますか？", "大蚊会叮人吸血吗？": "ガガンボは人を刺して吸血しますか？",
            "熊蜂为什么会声波授粉？": "マルハナバチが振動授粉をするのはなぜですか？", "怎么认出德国小蠊？": "チャバネゴキブリを見分けるには？"
        ],
        .ko: [
            "昆虫世界": "곤충 세계", "探索": "탐색", "图鉴": "도감", "问答": "질문", "讲解": "학습", "笔记": "노트",
            "观察室": "관찰실", "随机发现": "무작위 발견", "关于昆虫世界": "곤충 세계 정보", "关于": "정보",
            "博物馆之夜": "박물관의 밤", "纸感图鉴": "종이 도감", "三维标本": "3D 표본", "标本操作": "표본 도구",
            "收藏标本": "표본 즐겨찾기", "取消收藏": "즐겨찾기 해제", "问虫": "곤충에게 묻기", "分享": "공유",
            "图鉴资源不可用": "도감 자료를 사용할 수 없습니다", "搜索中文名、学名或拼音": "이름 또는 학명으로 검색",
            "按目筛选": "목으로 필터", "全部": "전체", "仅看收藏标本": "즐겨찾기만", "仅看有笔记的标本": "노트만",
            "沉浸式讲解": "몰입형 학습", "逐步观察": "단계별 관찰", "快速测验": "빠른 퀴즈",
            "田野笔记": "필드 노트", "学习足迹": "학습 기록", "添加观察照片": "관찰 사진 추가", "问虫 AI": "곤충 AI 질문",
            "把好奇心交给图鉴": "호기심을 도감에 맡기세요", "提问": "질문하기", "资料来源": "출처", "从这些问题开始": "이 질문부터 시작하세요",
            "语言": "언어", "跟随系统": "시스템 설정 따르기", "在线 AI 讲解": "온라인 AI 해설",
            "帝王蝶迁徙到哪里？": "왕나비는 어디로 이동하나요?", "大蚊会叮人吸血吗？": "각다귀는 사람을 물고 피를 빨까요?",
            "熊蜂为什么会声波授粉？": "뒤영벌은 왜 진동 수분을 하나요?", "怎么认出德国小蠊？": "독일바퀴를 어떻게 알아볼 수 있나요?"
        ],
        .es: [
            "昆虫世界": "Mundo de Insectos", "探索": "Explorar", "图鉴": "Catálogo", "问答": "Preguntar", "讲解": "Aprender", "笔记": "Notas",
            "观察室": "Sala de observación", "随机发现": "Descubrimiento aleatorio", "关于昆虫世界": "Acerca de Mundo de Insectos", "关于": "Acerca de",
            "博物馆之夜": "Noche de museo", "纸感图鉴": "Catálogo en papel", "三维标本": "Espécimen 3D", "标本操作": "Herramientas del espécimen",
            "收藏标本": "Guardar espécimen", "取消收藏": "Quitar de guardados", "问虫": "Preguntar al insecto", "分享": "Compartir",
            "图鉴资源不可用": "Los recursos del catálogo no están disponibles", "搜索中文名、学名或拼音": "Buscar por nombre común o científico",
            "按目筛选": "Filtrar por orden", "全部": "Todos", "仅看收藏标本": "Solo guardados", "仅看有笔记的标本": "Solo con notas",
            "沉浸式讲解": "LECCIÓN INMERSIVA", "逐步观察": "Observación paso a paso", "快速测验": "Cuestionario rápido",
            "田野笔记": "Notas de campo", "学习足迹": "Progreso de aprendizaje", "添加观察照片": "Añadir foto de observación", "问虫 AI": "Preguntar a IA",
            "把好奇心交给图鉴": "Deja que el catálogo responda", "提问": "Preguntar", "资料来源": "Fuentes", "从这些问题开始": "Prueba estas preguntas",
            "语言": "Idioma", "跟随系统": "Seguir al sistema", "在线 AI 讲解": "Explicaciones de IA en línea",
            "帝王蝶迁徙到哪里？": "¿Adónde migra la mariposa monarca?", "大蚊会叮人吸血吗？": "¿Las típulas pican o chupan sangre?",
            "熊蜂为什么会声波授粉？": "¿Por qué los abejorros polinizan por vibración?", "怎么认出德国小蠊？": "¿Cómo identifico una cucaracha alemana?"
        ],
        .ar: [
            "昆虫世界": "عالم الحشرات", "探索": "استكشاف", "图鉴": "الكتالوج", "问答": "أسئلة", "讲解": "تعلّم", "笔记": "ملاحظات",
            "观察室": "غرفة الملاحظة", "随机发现": "اكتشاف عشوائي", "关于昆虫世界": "حول عالم الحشرات", "关于": "حول",
            "博物馆之夜": "ليلة المتحف", "纸感图鉴": "دليل ورقي", "三维标本": "عيّنة ثلاثية الأبعاد", "标本操作": "أدوات العيّنة",
            "收藏标本": "حفظ العيّنة", "取消收藏": "إزالة من المحفوظات", "问虫": "اسأل حشرة", "分享": "مشاركة",
            "语言": "اللغة", "跟随系统": "اتباع النظام", "在线 AI 讲解": "شرح الذكاء الاصطناعي عبر الإنترنت",
            "拼音 · \\(pinyin)": "النطق الصيني · \\(pinyin)",
            "帝王蝶迁徙到哪里？": "إلى أين تهاجر الفراشة الملكية؟", "大蚊会叮人吸血吗？": "هل تلسع ذبابة الرافعة الناس أو تمتص الدم؟",
            "熊蜂为什么会声波授粉？": "لماذا تقوم النحلات الطنانة بالتلقيح بالاهتزاز؟", "怎么认出德国小蠊？": "كيف أتعرف على الصرصور الألماني؟"
        ]
    ]
}
