import Foundation

enum InsectWorldReleaseFeatures {
    /// AI Pro（DeepSeek 在线讲解的月/年自动续订订阅）自 1.1 起开放。
    /// 提交前必须完成：App Store Connect 里两档订阅商品与本版本一起提交审核、服务器配好
    /// Apple 根证书与 APP_APPLE_ID（ops/insect-world-ai/DEPLOYMENT.md）、真机 Sandbox 购买验证。
    static let aiSubscriptionsEnabled = true
}

enum InsectWorldProductID {
    static let catalogLifetime = "com.xinghebit.insectworld.catalog.lifetime"
    static let aiMonthly = "com.xinghebit.insectworld.ai.monthly"
    static let aiYearly = "com.xinghebit.insectworld.ai.yearly"

    static let catalogProducts: Set<String> = [catalogLifetime]
    static let aiProducts: Set<String> = [aiMonthly, aiYearly]
    static let all: Set<String> = InsectWorldReleaseFeatures.aiSubscriptionsEnabled
        ? catalogProducts.union(aiProducts)
        : catalogProducts
}

/// The free collection intentionally spans the major visual forms in the catalog.
/// Every other bundled specimen stays visible, but opens the full-catalog purchase sheet.
enum PremiumCatalogPolicy {
    static let starterSpecies = Set(starterRotation)

    /// An ordered rotation keeps the daily prompt deterministic while avoiding
    /// the unstable iteration order of a Set. Every featured specimen is free
    /// to open, so a daily prompt never leads directly to a paywall.
    static let starterRotation = [
        "rhinoceros-beetle", "monarch-butterfly", "honeybee", "dragonfly",
        "mantis", "ladybird", "cicada", "locust", "firefly", "stick-insect",
        "water-strider", "bumblebee",
        "longhorn-beetle", "swallowtail", "silk-moth", "hoverfly", "lacewing",
        "earwig", "mole-cricket", "diving-beetle", "jewel-beetle", "treehopper",
        "dobsonfly", "damselfly", "orchid-mantis", "termite-soldier",
        "caddisfly", "house-fly", "mosquito", "cockroach"
    ]

    static func requiresCatalogUnlock(speciesID: String) -> Bool {
        !starterSpecies.contains(speciesID)
    }

    static func dailyStarterSpeciesID(for date: Date = .now, calendar: Calendar = .current) -> String {
        let ordinal = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        return starterRotation[(ordinal - 1) % starterRotation.count]
    }
}

enum PremiumPaywall: String, Identifiable {
    case catalog
    case ai

    var id: String { rawValue }
}
