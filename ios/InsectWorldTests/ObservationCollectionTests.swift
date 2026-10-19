import XCTest
@testable import InsectWorld

final class ObservationCollectionTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private func date(_ string: String) -> Date { ISO8601DateFormatter().date(from: string)! }

    private let species: [(id: String, order: String)] = [
        ("ladybird", "coleoptera"), ("stag-beetle", "coleoptera"), ("hercules-beetle", "coleoptera"),
        ("monarch-butterfly", "lepidoptera"), ("honeybee", "hymenoptera"),
    ]

    func testCountsEachSpeciesOnceAndTracksProgressPerOrder() {
        let sightings = [
            InsectSighting(speciesID: "ladybird", observedAt: date("2026-05-01T09:00:00Z"), note: "a"),
            InsectSighting(speciesID: "ladybird", observedAt: date("2026-06-01T09:00:00Z"), note: "b"),
            InsectSighting(speciesID: "stag-beetle", observedAt: date("2026-07-01T09:00:00Z"), note: "c"),
            InsectSighting(speciesID: "honeybee", observedAt: date("2026-07-02T09:00:00Z"), note: "d"),
            InsectSighting(speciesID: "not-in-catalog", observedAt: date("2026-07-03T09:00:00Z"), note: "e"),
        ]
        let collection = ObservationCollection(sightings: sightings, species: species, calendar: calendar)

        XCTAssertEqual(collection.collectedCount, 3, "repeat sightings count once; unknown ids are ignored")
        XCTAssertEqual(collection.total, 5)
        XCTAssertEqual(collection.fraction, 0.6, accuracy: 0.0001)
        XCTAssertEqual(collection.orders.map(\.order), ["coleoptera", "lepidoptera", "hymenoptera"], "keeps catalog order")
        XCTAssertEqual(collection.orders.first { $0.order == "coleoptera" }, .init(order: "coleoptera", collected: 2, total: 3))
        XCTAssertEqual(collection.orders.first { $0.order == "lepidoptera" }?.collected, 0)
    }

    func testTimelineGroupsByMonthNewestFirst() {
        let sightings = [
            InsectSighting(speciesID: "ladybird", observedAt: date("2026-05-01T09:00:00Z"), note: "may-early"),
            InsectSighting(speciesID: "honeybee", observedAt: date("2026-05-20T09:00:00Z"), note: "may-late"),
            InsectSighting(speciesID: "stag-beetle", observedAt: date("2026-07-01T09:00:00Z"), note: "july"),
        ]
        let collection = ObservationCollection(sightings: sightings, species: species, calendar: calendar)

        XCTAssertEqual(collection.timeline.count, 2)
        XCTAssertEqual(collection.timeline[0].sightings.map(\.note), ["july"])
        XCTAssertEqual(collection.timeline[1].sightings.map(\.note), ["may-late", "may-early"])
        XCTAssertEqual(calendar.component(.month, from: collection.timeline[1].month), 5)
    }

    func testSeasonCalendarMergesYearsByMonth() {
        let sightings = [
            InsectSighting(speciesID: "ladybird", observedAt: date("2025-05-10T09:00:00Z"), note: "a"),
            InsectSighting(speciesID: "honeybee", observedAt: date("2026-05-12T09:00:00Z"), note: "b"),
            InsectSighting(speciesID: "ladybird", observedAt: date("2026-05-30T09:00:00Z"), note: "c"),
        ]
        let collection = ObservationCollection(sightings: sightings, species: species, calendar: calendar)

        XCTAssertEqual(collection.speciesByMonth[5], ["ladybird", "honeybee"])
        XCTAssertNil(collection.speciesByMonth[6])
    }

    func testEmptyCollection() {
        let collection = ObservationCollection(sightings: [], species: species, calendar: calendar)
        XCTAssertEqual(collection.collectedCount, 0)
        XCTAssertTrue(collection.timeline.isEmpty)
        XCTAssertEqual(collection.fraction, 0)
    }
}
