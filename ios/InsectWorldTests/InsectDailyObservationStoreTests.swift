import XCTest
@testable import InsectWorld

@MainActor
final class InsectDailyObservationStoreTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(secondsFromGMT: 0)!
        return value
    }

    func testCompletingTodayPersistsTheFreeDailyObservation() {
        let suite = "InsectDailyObservationStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let date = Date(timeIntervalSince1970: 1_704_067_200)
        let store = InsectDailyObservationStore(defaults: defaults)

        store.complete(speciesID: "ladybird", on: date, calendar: calendar)

        XCTAssertTrue(store.isComplete(on: date, calendar: calendar))
        XCTAssertEqual(InsectDailyObservationStore(defaults: defaults).currentStreak(on: date, calendar: calendar), 1)
    }

    func testStreakCountsOnlyConsecutiveDays() {
        let suite = "InsectDailyObservationStreakTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = InsectDailyObservationStore(defaults: defaults)
        let today = Date(timeIntervalSince1970: 1_704_326_400) // 2024-01-04 UTC

        store.complete(speciesID: "ladybird", on: today, calendar: calendar)
        store.complete(speciesID: "mantis", on: calendar.date(byAdding: .day, value: -1, to: today)!, calendar: calendar)
        store.complete(speciesID: "honeybee", on: calendar.date(byAdding: .day, value: -2, to: today)!, calendar: calendar)
        store.complete(speciesID: "dragonfly", on: calendar.date(byAdding: .day, value: -4, to: today)!, calendar: calendar)

        XCTAssertEqual(store.currentStreak(on: today, calendar: calendar), 3)
    }
}
