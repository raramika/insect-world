import XCTest
@testable import InsectWorld

@MainActor
final class NativeNavigationTests: XCTestCase {
    func testSurpriseMovesToAnotherBundledMetalSpecies() {
        let suite = "NativeNavigationTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(defaults: defaults)
        let original = model.speciesID

        model.surprise()

        XCTAssertEqual(model.destination, .explore)
        XCTAssertNotEqual(model.speciesID, original)
        XCTAssertEqual(defaults.string(forKey: "lastSpeciesID"), model.speciesID)
    }
}
