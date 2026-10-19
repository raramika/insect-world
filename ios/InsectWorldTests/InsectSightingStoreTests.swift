import XCTest
@testable import InsectWorld

@MainActor
final class InsectSightingStoreTests: XCTestCase {
    private func makeDefaults() -> (UserDefaults, String) {
        let suite = "InsectSightingStoreTests.\(UUID().uuidString)"
        return (UserDefaults(suiteName: suite)!, suite)
    }

    private func date(_ string: String) -> Date {
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: string)!
    }

    func testSightingsPersistAndListNewestObservationFirst() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = InsectSightingStore(defaults: defaults)

        store.save(InsectSighting(speciesID: "ladybird", observedAt: date("2026-05-01T09:00:00Z"), place: "后院月季", note: "两只"))
        store.save(InsectSighting(speciesID: "ladybird", observedAt: date("2026-06-12T16:30:00Z"), weather: .sunny, note: "在吃蚜虫"))
        store.save(InsectSighting(speciesID: "mantis", observedAt: date("2026-07-01T10:00:00Z"), place: "公园"))

        let reopened = InsectSightingStore(defaults: defaults)
        let ladybird = reopened.sightings(for: "ladybird")
        XCTAssertEqual(ladybird.map(\.note), ["在吃蚜虫", "两只"], "newest observation first")
        XCTAssertEqual(ladybird.first?.weather, .sunny)
        XCTAssertEqual(reopened.speciesIDs, ["ladybird", "mantis"])
    }

    func testEditingUpdatesInPlaceAndClearingEverythingRemovesTheSighting() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = InsectSightingStore(defaults: defaults)

        var sighting = InsectSighting(speciesID: "ant", note: "排成一列")
        store.save(sighting)
        sighting.place = "台阶缝"
        store.save(sighting)
        XCTAssertEqual(store.sightings(for: "ant").count, 1)
        XCTAssertEqual(store.sighting(id: sighting.id)?.place, "台阶缝")

        sighting.place = "  "
        sighting.note = "\n"
        store.save(sighting)
        XCTAssertTrue(store.sightings(for: "ant").isEmpty, "a sighting with nothing recorded is not kept")

        store.save(InsectSighting(speciesID: "ant"))
        XCTAssertTrue(store.sightings.isEmpty, "an empty new sighting is never saved")
    }

    func testOneCorruptSightingDoesNotLoseTheOthers() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let good = InsectSighting(speciesID: "ladybird", note: "七星")
        var json = String(data: try! JSONEncoder().encode([good]), encoding: .utf8)!
        json.removeLast()
        json += #",{"id":"not-a-uuid","speciesID":"x"}]"#
        defaults.set(Data(json.utf8), forKey: InsectSightingStore.storageKey)

        let store = InsectSightingStore(defaults: defaults)
        XCTAssertEqual(store.sightings.map(\.note), ["七星"])
        XCTAssertNotNil(defaults.data(forKey: InsectSightingStore.storageKey + ".unreadable"))
    }

    /// 旧版本存下的照片记录没有 sightingID：升级后必须照常读出，不能当作坏数据丢掉。
    func testPhotosSavedBeforeSightingsStillLoad() throws {
        let (defaults, suite) = makeDefaults()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("SightingPhotos-\(UUID().uuidString)")
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: directory)
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data([0x01]).write(to: directory.appendingPathComponent("old.image"))
        let legacy = #"[{"id":"6F1F7C2A-1111-4C1C-9E8A-1D3B2A4C5D6E","speciesID":"ladybird","filename":"old.image","caption":"旧照片","createdAt":700000000}]"#
        defaults.set(Data(legacy.utf8), forKey: "insectFieldPhotos.v1")

        let store = InsectFieldPhotoStore(defaults: defaults, directory: directory)
        let photo = try XCTUnwrap(store.photos(for: "ladybird").first)
        XCTAssertEqual(photo.caption, "旧照片")
        XCTAssertNil(photo.sightingID)
        XCTAssertNil(defaults.data(forKey: "insectFieldPhotos.v1.unreadable"))
    }

    func testRemovingASightingsPhotosLeavesOtherPhotosAlone() throws {
        let (defaults, suite) = makeDefaults()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("SightingPhotos-\(UUID().uuidString)")
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: directory)
        }
        let photos = InsectFieldPhotoStore(defaults: defaults, directory: directory)
        let sightingID = UUID()
        let attached = try photos.add(data: Data([0x01]), speciesID: "ladybird", sightingID: sightingID)
        let loose = try photos.add(data: Data([0x02]), speciesID: "ladybird")
        XCTAssertEqual(photos.photos(forSighting: sightingID).map(\.id), [attached.id])

        photos.removeAll(forSighting: sightingID)

        XCTAssertEqual(photos.photos(for: "ladybird").map(\.id), [loose.id])
        XCTAssertNil(photos.data(for: attached))
        XCTAssertNotNil(photos.data(for: loose))
        let reopened = InsectFieldPhotoStore(defaults: defaults, directory: directory)
        XCTAssertEqual(reopened.photos(for: "ladybird").first?.sightingID, nil)
    }

    func testMarkdownListsEachSightingWithItsDetails() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = InsectSightingStore(defaults: defaults)
        let sighting = InsectSighting(
            speciesID: "monarch-butterfly",
            observedAt: date("2026-09-20T14:05:00Z"),
            place: "Riverside meadow",
            weather: .partlyCloudy,
            note: "Nectaring on milkweed\nAbout ten of them"
        )
        store.save(sighting)

        let markdown = store.markdown(
            nameForSpeciesID: { _ in "Monarch Butterfly" },
            photoCount: { $0 == sighting.id ? 2 : 0 },
            language: .en
        )

        let text = try? XCTUnwrap(markdown)
        XCTAssertTrue(text?.contains("### Monarch Butterfly") ?? false)
        XCTAssertTrue(text?.contains("Riverside meadow · Partly cloudy · 2 photos") ?? false, text ?? "")
        XCTAssertTrue(text?.contains("  - Notes: Nectaring on milkweed\n    About ten of them") ?? false, text ?? "")
        XCTAssertNil(InsectSightingStore(defaults: UserDefaults(suiteName: "empty.\(UUID().uuidString)")!)
            .markdown(nameForSpeciesID: { _ in nil }, photoCount: { _ in 0 }, language: .en))
    }
}
