import Foundation

enum InsectWorldReleaseFeatures {
    /// AI Pro remains implemented, but is not offered in the initial App Store release.
    /// Enable only after physical-device Sandbox purchase verification is complete.
    static let aiSubscriptionsEnabled = false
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
    static let starterSpecies: Set<String> = [
        "rhinoceros-beetle", "monarch-butterfly", "honeybee", "dragonfly",
        "mantis", "ladybird", "cicada", "locust", "firefly", "stick-insect",
        "water-strider", "bumblebee"
    ]

    /// An ordered rotation keeps the daily prompt deterministic while avoiding
    /// the unstable iteration order of a Set. Every featured specimen is free
    /// to open, so a daily prompt never leads directly to a paywall.
    static let starterRotation = [
        "rhinoceros-beetle", "monarch-butterfly", "honeybee", "dragonfly",
        "mantis", "ladybird", "cicada", "locust", "firefly", "stick-insect",
        "water-strider", "bumblebee"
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
