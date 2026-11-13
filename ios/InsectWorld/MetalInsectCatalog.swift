import Foundation
import simd

struct MetalInsectCatalog: Decodable {
    private final class Cache: @unchecked Sendable {
        private let lock = NSLock()
        private var values: [String: MetalInsectCatalog] = [:]

        func value(for key: String) -> MetalInsectCatalog? {
            lock.lock()
            defer { lock.unlock() }
            return values[key]
        }

        func insert(_ value: MetalInsectCatalog, for key: String) {
            lock.lock()
            values[key] = value
            lock.unlock()
        }
    }

    private static let cache = Cache()

    enum Language: String, Decodable {
        case zh
        case zhHant = "zh-Hant"
        case en
        case ja
        case ko
        case es
        case ar

        var appLanguage: AppLanguage {
            switch self {
            case .zh: .zhHans
            case .zhHant: .zhHant
            case .en: .en
            case .ja: .ja
            case .ko: .ko
            case .es: .es
            case .ar: .ar
            }
        }

        var usesChineseCatalog: Bool {
            self == .zh || self == .zhHant
        }

        static var preferred: Self {
            switch AppStrings.language.resolved {
            case .zhHans, .system: .zh
            case .zhHant: .zhHant
            case .en: .en
            case .fr, .de: .en
            case .ja: .ja
            case .ko: .ko
            case .es: .es
            case .ar: .ar
            }
        }
    }

    struct Species: Decodable, Identifiable, Hashable {
        struct Hotspot: Decodable, Identifiable, Hashable {
            let id: String
            let label: String
            let note: String
            let anchor: String
            let tone: String
        }

        struct Fact: Decodable, Hashable {
            let key: String
            let value: String
        }

        let id: String
        let name: String
        let pinyin: String?
        let latin: String
        let epithet: String
        let order: String
        let summary: String
        let facts: [Fact]
        let hotspots: [Hotspot]
        let ecology: String
        let trivia: String
        let metamorphosis: String
        let lifecycle: [String]
        let range: String
        let status: String
        let relatives: [String]
        let accent: String
        let photoURL: URL?

        var hotspotTones: [(anchor: String, tone: SIMD4<Float>)] {
            hotspots.map { ($0.anchor, Self.color(for: $0.tone)) }
        }

        private static func color(for tone: String) -> SIMD4<Float> {
            switch tone {
            case "lavender": SIMD4(0.33, 0.43, 0.78, 1)
            case "sage": SIMD4(0.24, 0.53, 0.37, 1)
            case "amber": SIMD4(0.79, 0.52, 0.12, 1)
            default: SIMD4(0.76, 0.28, 0.20, 1)
            }
        }
    }

    struct Guide: Decodable {
        struct LessonStep: Decodable, Identifiable {
            let title: String
            let body: String
            let anchor: String?
            var id: String { title }
        }

        struct QuizQuestion: Decodable, Identifiable {
            let question: String
            let options: [String]
            let answer: Int
            let explain: String
            var id: String { question }
        }

        struct Story: Decodable {
            let title: String
            let body: String
        }

        let lesson: [LessonStep]
        let motion: Story
        let quiz: [QuizQuestion]
        let habitat: Story
    }

    let language: Language
    let insects: [Species]
    let guides: [String: Guide]

    static func load(language: Language = .preferred, bundle: Bundle = .main) -> MetalInsectCatalog {
        let key = "\(bundle.bundleURL.path)::\(language.rawValue)"
        if let cached = cache.value(for: key) { return cached }

        let catalog = catalog(named: language, bundle: bundle)
            ?? (language != .en ? catalog(named: .en, bundle: bundle) : nil)
            ?? catalog(named: .zh, bundle: bundle)
            ?? MetalInsectCatalog(language: .zh, insects: [], guides: [:])
        cache.insert(catalog, for: key)
        return catalog
    }

    private static func catalog(named language: Language, bundle: Bundle) -> MetalInsectCatalog? {
        guard let url = bundle.url(forResource: "catalog.\(language.rawValue)", withExtension: "json"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              let catalog = try? JSONDecoder().decode(MetalInsectCatalog.self, from: data) else {
            return nil
        }
        guard catalog.language == language else {
            return nil
        }
        return catalog
    }
}
