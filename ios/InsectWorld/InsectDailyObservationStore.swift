import Foundation
import Observation

/// A local-only daily observation log. It deliberately stores a species ID,
/// not location, photos, or an account identity, so the habit feature remains
/// useful offline and does not change the app's privacy surface.
@MainActor
@Observable
final class InsectDailyObservationStore {
    private let defaults: UserDefaults
    private let storageKey = "insectDailyObservations.v1"
    private(set) var speciesByDay: [String: String] = [:]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        speciesByDay = defaults.dictionary(forKey: storageKey) as? [String: String] ?? [:]
    }

    func complete(speciesID: String, on date: Date = .now, calendar: Calendar = .current) {
        speciesByDay[dayKey(for: date, calendar: calendar)] = speciesID
        prune(on: date, calendar: calendar)
        persist()
    }

    func isComplete(on date: Date = .now, calendar: Calendar = .current) -> Bool {
        speciesByDay[dayKey(for: date, calendar: calendar)] != nil
    }

    func currentStreak(on date: Date = .now, calendar: Calendar = .current) -> Int {
        var currentDay = calendar.startOfDay(for: date)
        var streak = 0
        while speciesByDay[dayKey(for: currentDay, calendar: calendar)] != nil {
            streak += 1
            guard let previousDay = calendar.date(byAdding: .day, value: -1, to: currentDay) else { break }
            currentDay = previousDay
        }
        return streak
    }

    private func dayKey(for date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private func prune(on date: Date, calendar: Calendar) {
        guard let cutoff = calendar.date(byAdding: .day, value: -366, to: date) else { return }
        let cutoffKey = dayKey(for: cutoff, calendar: calendar)
        speciesByDay = speciesByDay.filter { $0.key >= cutoffKey }
    }

    private func persist() {
        defaults.set(speciesByDay, forKey: storageKey)
    }
}
