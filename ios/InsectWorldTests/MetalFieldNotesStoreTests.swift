import XCTest
@testable import InsectWorld

@MainActor
final class MetalFieldNotesStoreTests: XCTestCase {
    func testTrimsWritesAndRestoresInMostRecentOrder() {
        let suite = "MetalFieldNotesStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = MetalFieldNotesStore(defaults: defaults)

        store.write("  观察到鞘翅反光  ", for: "ladybird")
        store.write("前足很有力", for: "mantis")

        XCTAssertEqual(store.text(for: "ladybird"), "观察到鞘翅反光")
        XCTAssertEqual(store.entries.first?.speciesID, "mantis")
        XCTAssertEqual(MetalFieldNotesStore(defaults: defaults).text(for: "ladybird"), "观察到鞘翅反光")
    }

    func testBlankWriteRemovesTheNote() {
        let suite = "MetalFieldNotesStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = MetalFieldNotesStore(defaults: defaults)
        store.write("保留观察", for: "honeybee")

        store.write(" \n ", for: "honeybee")

        XCTAssertFalse(store.contains("honeybee"))
        XCTAssertTrue(store.entries.isEmpty)
    }

    func testTemplateAppendsWithoutReplacingAnExistingObservation() {
        let suite = "MetalFieldNotesTemplateTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = MetalFieldNotesStore(defaults: defaults)
        store.write("已见鞘翅反光", for: "ladybird")

        store.appendTemplate("外形：\n\n最显眼的结构：", for: "ladybird")

        XCTAssertEqual(store.text(for: "ladybird"), "已见鞘翅反光\n\n外形：\n\n最显眼的结构：")
    }

    func testExportsAllNotesAsPortableMarkdown() {
        let suite = "MetalFieldNotesStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = MetalFieldNotesStore(defaults: defaults)
        store.write("发现水面张力", for: "water-strider")
        store.write("鞘翅反光明显", for: "ladybird")

        let markdown = store.exportMarkdown { ["water-strider": "水黾", "ladybird": "七星瓢虫"][$0] }

        XCTAssertTrue(markdown.hasPrefix("# 昆虫世界 · 观察笔记"))
        XCTAssertTrue(markdown.contains("## 水黾\n\n发现水面张力"))
        XCTAssertTrue(markdown.contains("## 七星瓢虫\n\n鞘翅反光明显"))
    }

    func testQuestionHistoryDeduplicatesAndRestoresLocally() {
        let suite = "InsectQuestionHistoryStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = InsectQuestionHistoryStore(defaults: defaults)

        store.append(question: "帝王蝶迁徙到哪里？", speciesID: "monarch-butterfly", speciesName: "帝王蝶", answer: "越冬于墨西哥。", sources: ["分布范围"])
        store.append(question: "帝王蝶迁徙到哪里？", speciesID: "monarch-butterfly", speciesName: "帝王蝶", answer: "越冬于墨西哥中部。", sources: ["分布范围"])

        XCTAssertEqual(store.records.count, 1)
        XCTAssertEqual(store.records.first?.answer, "越冬于墨西哥中部。")
        XCTAssertEqual(InsectQuestionHistoryStore(defaults: defaults).records.first?.speciesID, "monarch-butterfly")
    }

    func testLearningProgressRestoresLatestQuizAttempt() {
        let suite = "InsectLearningProgressStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = InsectLearningProgressStore(defaults: defaults)

        store.record(speciesID: "monarch-butterfly", questionID: "migration", selectedIndex: 0, correctIndex: 1)
        store.record(speciesID: "monarch-butterfly", questionID: "migration", selectedIndex: 1, correctIndex: 1)

        XCTAssertEqual(store.selectedAnswer(for: "monarch-butterfly", questionID: "migration"), 1)
        XCTAssertEqual(store.correctCount(for: "monarch-butterfly"), 1)
        XCTAssertEqual(InsectLearningProgressStore(defaults: defaults).correctCount(for: "monarch-butterfly"), 1)
    }

    func testLearningProgressBuildsSummaryAndSelectsAReviewSpecies() {
        let suite = "InsectLearningProgressSummaryTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = InsectLearningProgressStore(defaults: defaults)
        store.record(speciesID: "ladybird", questionID: "marking", selectedIndex: 0, correctIndex: 1)
        store.record(speciesID: "ladybird", questionID: "food", selectedIndex: 0, correctIndex: 1)
        store.record(speciesID: "mantis", questionID: "leg", selectedIndex: 1, correctIndex: 1)

        XCTAssertEqual(store.summary(totalQuestions: 126), InsectLearningSummary(answered: 3, correct: 1, totalQuestions: 126))
        XCTAssertEqual(store.nextReviewSpeciesID(), "ladybird")
        XCTAssertEqual(store.nextReviewQuestionID(for: "ladybird"), "food")
        XCTAssertNil(store.nextReviewQuestionID(for: "mantis"))
    }

    func testFavoritesPersistAndToggle() {
        let suite = "InsectFavoritesStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = InsectFavoritesStore(defaults: defaults)

        store.toggle("monarch-butterfly")
        XCTAssertTrue(store.contains("monarch-butterfly"))
        XCTAssertTrue(InsectFavoritesStore(defaults: defaults).contains("monarch-butterfly"))
        store.toggle("monarch-butterfly")
        XCTAssertFalse(store.contains("monarch-butterfly"))
    }

    func testLearningProfileExportsFavoritesProgressQuestionsAndNotes() {
        let suite = "InsectLearningProfileExporterTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let favorites = InsectFavoritesStore(defaults: defaults)
        let notes = MetalFieldNotesStore(defaults: defaults)
        let progress = InsectLearningProgressStore(defaults: defaults)
        let questions = InsectQuestionHistoryStore(defaults: defaults)
        let photoDirectory = FileManager.default.temporaryDirectory.appendingPathComponent("InsectLearningProfileExporterTests-\(UUID().uuidString)")
        let fieldPhotos = InsectFieldPhotoStore(defaults: defaults, directory: photoDirectory)
        defer { try? FileManager.default.removeItem(at: photoDirectory) }
        favorites.toggle("monarch-butterfly")
        notes.write("橙黑翅脉很清晰", for: "monarch-butterfly")
        progress.record(speciesID: "monarch-butterfly", questionID: "warning", selectedIndex: 1, correctIndex: 1)
        questions.append(question: "帝王蝶迁徙到哪里？", speciesID: "monarch-butterfly", speciesName: "帝王蝶", answer: "越冬于墨西哥。", sources: ["分布范围"])
        try? fieldPhotos.add(data: Data([0x01]), speciesID: "monarch-butterfly")
        if let photo = fieldPhotos.photos(for: "monarch-butterfly").first {
            fieldPhotos.updateCaption("晨间停栖于乳草", for: photo)
        }
        let catalog = MetalInsectCatalog.load(language: .zh, bundle: Bundle(for: AppModel.self))

        let markdown = InsectLearningProfileExporter(
            catalog: catalog,
            favorites: favorites,
            notes: notes,
            progress: progress,
            questionHistory: questions,
            fieldPhotos: fieldPhotos
        ).markdown()

        XCTAssertTrue(markdown.contains("# 昆虫世界 · 我的学习档案"))
        XCTAssertTrue(markdown.contains("帝王蝶（Danaus plexippus）"))
        XCTAssertTrue(markdown.contains("已掌握：1 题"))
        XCTAssertTrue(markdown.contains("来源：分布范围"))
        XCTAssertTrue(markdown.contains("橙黑翅脉很清晰"))
        XCTAssertTrue(markdown.contains("## 观察照片索引"))
        XCTAssertTrue(markdown.contains("帝王蝶"))
        XCTAssertTrue(markdown.contains("晨间停栖于乳草"))
    }

    func testEnglishLearningProfileExportsEnglishHeadingsAndSpecimenNames() {
        let suite = "InsectLearningProfileEnglishTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let favorites = InsectFavoritesStore(defaults: defaults)
        let notes = MetalFieldNotesStore(defaults: defaults)
        let progress = InsectLearningProgressStore(defaults: defaults)
        let questions = InsectQuestionHistoryStore(defaults: defaults)
        let photoDirectory = FileManager.default.temporaryDirectory.appendingPathComponent("InsectLearningProfileEnglishTests-\(UUID().uuidString)")
        let fieldPhotos = InsectFieldPhotoStore(defaults: defaults, directory: photoDirectory)
        defer { try? FileManager.default.removeItem(at: photoDirectory) }
        favorites.toggle("monarch-butterfly")
        notes.write("Orange and black wing veins are clear.", for: "monarch-butterfly")
        progress.record(speciesID: "monarch-butterfly", questionID: "warning", selectedIndex: 1, correctIndex: 1)
        questions.append(question: "Where does it migrate?", speciesID: "monarch-butterfly", speciesName: "Monarch Butterfly", answer: "It winters in Mexico.", sources: ["Range"])
        let catalog = MetalInsectCatalog.load(language: .en, bundle: Bundle(for: AppModel.self))

        let markdown = InsectLearningProfileExporter(
            catalog: catalog,
            favorites: favorites,
            notes: notes,
            progress: progress,
            questionHistory: questions,
            fieldPhotos: fieldPhotos
        ).markdown()

        XCTAssertTrue(markdown.contains("# Insect World · My learning profile"))
        XCTAssertTrue(markdown.contains("## Favorite specimens"))
        XCTAssertTrue(markdown.contains("Monarch Butterfly (Danaus plexippus)"))
        XCTAssertTrue(markdown.contains("- Mastered: 1 question"))
        XCTAssertTrue(markdown.contains("Sources: Range"))
        XCTAssertTrue(markdown.contains("## Field notes"))
        XCTAssertTrue(markdown.contains("# Insect World · Observation notes"))
    }

    func testFieldPhotosPersistDataAndCanBeRemoved() throws {
        let suite = "InsectFieldPhotoStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("InsectFieldPhotoStoreTests-\(UUID().uuidString)")
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: directory)
        }
        let store = InsectFieldPhotoStore(defaults: defaults, directory: directory)

        try store.add(data: Data([0x01, 0x02, 0x03]), speciesID: "monarch-butterfly")
        let photo = try XCTUnwrap(store.photos(for: "monarch-butterfly").first)
        XCTAssertEqual(store.data(for: photo), Data([0x01, 0x02, 0x03]))
        store.updateCaption("  橙黑警戒色清晰  ", for: photo)
        let restored = try XCTUnwrap(InsectFieldPhotoStore(defaults: defaults, directory: directory).photos(for: "monarch-butterfly").first)
        XCTAssertEqual(restored.caption, "橙黑警戒色清晰")
        store.remove(photo)
        XCTAssertTrue(store.photos(for: "monarch-butterfly").isEmpty)
    }

    /// 编辑框的绑定把写进去的值立刻读回来：存进去的若被 trim，行尾空格与回车一敲就消失。
    func testEditingKeepsTrailingSpacesAndNewlinesUntilExport() {
        let suite = "MetalFieldNotesStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = MetalFieldNotesStore(defaults: defaults)

        store.edit("hello ", for: "ladybird")
        XCTAssertEqual(store.text(for: "ladybird"), "hello ", "space typed at the end must survive the binding round-trip")
        store.edit("hello world\n", for: "ladybird")
        XCTAssertEqual(store.text(for: "ladybird"), "hello world\n")

        let markdown = store.exportMarkdown(nameForSpeciesID: { _ in "Ladybird" }, language: .en)
        XCTAssertTrue(markdown.contains("## Ladybird\n\nhello world\n"), markdown)
        XCTAssertFalse(markdown.contains("hello world\n\n\n"), "export trims the trailing newline")

        store.edit("  \n ", for: "ladybird")
        XCTAssertFalse(store.contains("ladybird"), "whitespace-only text still deletes the note")
    }

    func testEditingCaptionKeepsSpacesWhileTyping() throws {
        let suite = "InsectFieldPhotoStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("InsectFieldPhotoStoreTests-\(UUID().uuidString)")
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: directory)
        }
        let store = InsectFieldPhotoStore(defaults: defaults, directory: directory)
        try store.add(data: Data([0x01]), speciesID: "monarch-butterfly")
        var photo = try XCTUnwrap(store.photos(for: "monarch-butterfly").first)

        store.editCaption("orange ", for: photo)
        photo = try XCTUnwrap(store.photos(for: "monarch-butterfly").first)
        XCTAssertEqual(photo.caption, "orange ")
        store.editCaption("   ", for: photo)
        XCTAssertNil(try XCTUnwrap(store.photos(for: "monarch-butterfly").first).caption)
    }
}
