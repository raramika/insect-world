import Foundation

enum DailySpecimenRotation {
    static let ids = [
        "rhinoceros-beetle", "monarch-butterfly", "honeybee", "dragonfly",
        "mantis", "ladybird", "cicada", "locust", "firefly", "stick-insect",
        "water-strider", "bumblebee",
        "longhorn-beetle", "swallowtail", "silk-moth", "hoverfly", "lacewing",
        "earwig", "mole-cricket", "diving-beetle", "jewel-beetle", "treehopper",
        "dobsonfly", "damselfly", "orchid-mantis", "termite-soldier",
        "caddisfly", "house-fly", "mosquito", "cockroach"
    ]

    static func id(for date: Date, calendar: Calendar = .current) -> String {
        let day = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        return ids[(day - 1) % ids.count]
    }
}
