import XCTest
@testable import InsectWorld

@MainActor
final class ResilienceTests: XCTestCase {
    private func makeDefaults() -> (UserDefaults, String) {
        let suite = "ResilienceTests.\(UUID().uuidString)"
        return (UserDefaults(suiteName: suite)!, suite)
    }

    /// 一条记录解不开，原先整份笔记当作空的，下一次保存把所有笔记一起抹掉。
    func testOneCorruptNoteDoesNotWipeTheOthersAndRawDataIsKept() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let raw = """
        {"ladybird":{"speciesID":"ladybird","text":"七个黑点","updatedAt":700000000},
         "mantis":{"speciesID":"mantis","text":42}}
        """.data(using: .utf8)!
        defaults.set(raw, forKey: "metal-field-notes.v1")

        let store = MetalFieldNotesStore(defaults: defaults)
        XCTAssertEqual(store.text(for: "ladybird"), "七个黑点")
        XCTAssertFalse(store.contains("mantis"))
        XCTAssertEqual(defaults.data(forKey: "metal-field-notes.v1.unreadable"), raw)

        // 之后的保存只会覆盖主键，备份保留第一次读坏时的原样
        store.write("新的观察", for: "honeybee")
        MetalFieldNotesStore(defaults: defaults).write("再写一条", for: "ant")
        XCTAssertEqual(defaults.data(forKey: "metal-field-notes.v1.unreadable"), raw)
    }

    func testUnreadableHistoryIsBackedUpInsteadOfSilentlyDropped() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let garbage = Data("not json".utf8)
        defaults.set(garbage, forKey: "insectQuestionHistory.v1")

        let store = InsectQuestionHistoryStore(defaults: defaults)
        XCTAssertTrue(store.records.isEmpty)
        XCTAssertEqual(defaults.data(forKey: "insectQuestionHistory.v1.unreadable"), garbage)
    }

    func testOrphanedPhotoFilesAreRemovedButReferencedOnesStay() throws {
        let (defaults, suite) = makeDefaults()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("ResilienceTests-\(UUID().uuidString)")
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: directory)
        }
        let store = InsectFieldPhotoStore(defaults: defaults, directory: directory)
        try store.add(data: Data([0x01]), speciesID: "ladybird")
        let orphan = directory.appendingPathComponent("orphan.jpg")
        try Data([0x02]).write(to: orphan)

        let reopened = InsectFieldPhotoStore(defaults: defaults, directory: directory)
        XCTAssertEqual(reopened.photos(for: "ladybird").count, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: orphan.path))
    }

    /// 退款后再启动：上次停留的付费标本不能继续开着。
    func testLostEntitlementMovesOffAPremiumSpecimen() async {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("stag-beetle", forKey: "lastSpeciesID")
        let model = AppModel(defaults: defaults)
        XCTAssertEqual(model.speciesID, "stag-beetle", "before entitlements load, keep what the user last viewed")

        await model.purchases.refreshEntitlements()

        XCTAssertTrue(PremiumCatalogPolicy.starterSpecies.contains(model.speciesID))
        XCTAssertNil(model.paywall)
    }
}
