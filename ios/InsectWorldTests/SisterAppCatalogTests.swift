import UIKit
import XCTest
@testable import InsectWorld

final class SisterAppCatalogTests: XCTestCase {
    private let packLanguages: [AppLanguage] = [.fr, .de, .ja, .ko, .es, .ar]

    func testCatalogNeverListsTheHostApp() {
        XCTAssertFalse(SisterAppCatalog.featured.isEmpty)
        XCTAssertFalse(SisterAppCatalog.all.contains { $0.id == SisterAppCatalog.hostAppID })
        XCTAssertFalse(SisterAppCatalog.featured.contains { $0.id == SisterAppCatalog.hostAppID })
    }

    func testCatalogIDsAreUniqueAndNumeric() {
        let ids = SisterAppCatalog.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
        for app in SisterAppCatalog.all {
            XCTAssertFalse(app.id.isEmpty, app.name)
            XCTAssertTrue(app.id.allSatisfy { $0.isASCII && $0.isNumber }, app.name)
            XCTAssertEqual(app.storeURL.absoluteString, "https://apps.apple.com/app/id\(app.id)")
            XCTAssertFalse(app.name.isEmpty)
            XCTAssertNotNil(UIImage(systemName: app.symbol), app.symbol)
        }
    }

    func testTitleAndTaglinesAreLocalizedInEveryInterfaceLanguage() {
        var copy = [(SisterAppCatalog.sectionTitleKey, SisterAppCatalog.sectionTitleEnglish)]
        copy += SisterAppCatalog.all.map { ($0.taglineKey, $0.taglineEnglish) }
        XCTAssertEqual(Set(copy.map(\.0)).count, copy.count)
        for (chinese, english) in copy {
            XCTAssertFalse(chinese.isEmpty)
            XCTAssertFalse(english.isEmpty)
            XCTAssertLessThanOrEqual(english.count, 44, english)
            XCTAssertEqual(AppStrings.text(chinese, english, language: .zhHans), chinese)
            XCTAssertEqual(AppStrings.text(chinese, english, language: .en), english)
            XCTAssertNotEqual(AppStrings.text(chinese, english, language: .zhHant), english)
            for language in packLanguages {
                let text = AppStrings.text(chinese, english, language: language)
                XCTAssertNotEqual(text, english, "\(language) is missing \(chinese)")
                XCTAssertNotEqual(text, chinese, "\(language) is missing \(chinese)")
                XCTAssertLessThanOrEqual(text.count, 44, "\(language): \(chinese)")
            }
        }
    }

    func testChineseStoreNameIsUsedOnlyInChinese() throws {
        let curio = try XCTUnwrap(SisterAppCatalog.all.first { $0.id == "6828885849" })
        XCTAssertEqual(curio.displayName(language: .zhHans), "知象实验室")
        XCTAssertEqual(curio.displayName(language: .zhHant), "知象實驗室")
        XCTAssertEqual(curio.displayName(language: .en), "CurioMatter: 3D Science Lab")
        XCTAssertEqual(curio.displayName(language: .ja), "CurioMatter: 3D Science Lab")
        let star = try XCTUnwrap(SisterAppCatalog.all.first { $0.id == "6799640893" })
        for language in AppLanguage.allCases where language != .system {
            XCTAssertEqual(star.displayName(language: language), "Star Explorer: Night Sky Map")
        }
    }
}
