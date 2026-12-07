import Foundation

/// One of our other App Store apps, promoted in the "More apps" section of About.
struct SisterApp: Identifiable, Equatable, Sendable {
    /// App Store ID.
    let id: String
    let name: String
    /// Chinese App Store name, when it differs from `name`.
    var chineseName: String?
    /// Simplified Chinese tagline; like every other string in the app it is also the key in the `ui.*.json` language packs.
    let taglineKey: String
    let taglineEnglish: String
    let symbol: String

    var storeURL: URL {
        URL(string: "https://apps.apple.com/app/id\(id)")!
    }

    func displayName(language: AppLanguage = AppStrings.language) -> String {
        AppStrings.text(chineseName ?? name, name, language: language)
    }

    func tagline(language: AppLanguage = AppStrings.language) -> String {
        AppStrings.text(taglineKey, taglineEnglish, language: language)
    }
}

enum SisterAppCatalog {
    /// This app's own App Store ID; it is never promoted to itself.
    static let hostAppID = "6802111841"

    static let sectionTitleKey = "更多应用"
    static let sectionTitleEnglish = "More apps"

    static func sectionTitle(language: AppLanguage = AppStrings.language) -> String {
        AppStrings.text(sectionTitleKey, sectionTitleEnglish, language: language)
    }

    /// To promote another app, add one line here and its tagline to every `ui.*.json`.
    static let all: [SisterApp] = [
        SisterApp(id: "6799640893", name: "Star Explorer: Night Sky Map",
                  taglineKey: "举起手机，认出头顶的星星", taglineEnglish: "Identify stars and planets overhead", symbol: "moon.stars"),
        SisterApp(id: "6828885849", name: "CurioMatter: 3D Science Lab", chineseName: "知象实验室",
                  taglineKey: "动手探索 3D 科学原理", taglineEnglish: "Interactive 3D science lessons", symbol: "atom"),
        SisterApp(id: "6774684207", name: "MuseLens: AI Museum Guide",
                  taglineKey: "逛博物馆的 AI 讲解员", taglineEnglish: "An AI guide for museum visits", symbol: "building.columns"),
        SisterApp(id: "6790362436", name: "PetBox: Virtual Pet Companion",
                  taglineKey: "领养萌宠，每天陪伴互动", taglineEnglish: "Adopt and care for a virtual pet", symbol: "pawprint")
    ]

    static var featured: [SisterApp] {
        all.filter { $0.id != hostAppID }
    }
}
