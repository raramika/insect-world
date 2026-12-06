import XCTest
@testable import InsectWorld

@MainActor
final class ReviewPromptServiceTests: XCTestCase {
    private var suiteName = ""
    private var defaults: UserDefaults!
    private var clock = Date(timeIntervalSince1970: 1_800_000_000)
    private let day: TimeInterval = 86_400

    override func setUp() {
        super.setUp()
        suiteName = "review-prompt-tests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        clock = Date(timeIntervalSince1970: 1_800_000_000)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    private func makeService(version: String = "1.0") -> ReviewPromptService {
        ReviewPromptService(defaults: defaults, appVersion: version, now: { [unowned self] in self.clock })
    }

    /// Records `times` positive moments and returns how many of them asked.
    @discardableResult
    private func record(_ service: ReviewPromptService, times: Int = 1) -> Int {
        (0..<times).filter { _ in service.recordPositiveMoment() }.count
    }

    func testDoesNotAskBeforeThirdPositiveMoment() {
        let service = makeService()
        clock += 3 * day
        XCTAssertEqual(record(service, times: 2), 0)
        XCTAssertTrue(service.recordPositiveMoment())
    }

    func testDoesNotAskWithinTwoDaysOfFirstLaunch() {
        let service = makeService()
        clock += 1 * day
        XCTAssertEqual(record(service, times: 5), 0, "Too soon after install")

        clock += 1 * day
        XCTAssertTrue(service.recordPositiveMoment())
    }

    func testFirstLaunchDateSurvivesLaterLaunches() {
        _ = makeService()
        clock += 2 * day
        let relaunched = makeService()
        relaunched.registerFirstLaunchIfNeeded()
        XCTAssertEqual(record(relaunched, times: 3), 1, "Install age counts from the first launch")
    }

    func testAsksAtMostOncePerVersion() {
        let service = makeService(version: "1.0")
        clock += 2 * day
        XCTAssertEqual(record(service, times: 3), 1)

        clock += 200 * day
        XCTAssertEqual(record(makeService(version: "1.0"), times: 10), 0, "Never twice on the same version")
    }

    func testAsksAgainOnNewVersionOnlyAfter120Days() {
        let first = makeService(version: "1.0")
        clock += 2 * day
        XCTAssertEqual(record(first, times: 3), 1)

        clock += 119 * day
        XCTAssertEqual(record(makeService(version: "1.1")), 0, "Too soon after the last ask")

        clock += 1 * day
        XCTAssertEqual(record(makeService(version: "1.1")), 1)
        XCTAssertEqual(record(makeService(version: "1.1")), 0)
    }

    func testSavingThirdNewSightingAfterTwoDaysRequestsReview() {
        let model = AppModel(defaults: defaults, reviewPrompt: makeService())
        clock += 2 * day

        var existing = InsectSighting(speciesID: "ladybird")
        existing.place = "Garden"
        model.sightings.save(existing)
        model.beginSightingEdit(existing)
        model.sightingEdit?.draft.place = "Edited"
        model.saveSightingEdit()
        XCTAssertEqual(model.reviewRequestCount, 0, "Editing an old sighting is not a new moment")

        for place in ["Pond", "Meadow"] {
            model.beginNewSighting(speciesID: "ladybird")
            model.sightingEdit?.draft.place = place
            model.saveSightingEdit()
        }
        XCTAssertEqual(model.reviewRequestCount, 0)

        model.beginNewSighting(speciesID: "ladybird")
        model.sightingEdit?.draft.place = "Forest"
        model.saveSightingEdit()
        XCTAssertEqual(model.reviewRequestCount, 1)
    }
}
