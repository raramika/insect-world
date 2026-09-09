import XCTest
@testable import InsectWorld

final class MetalAssetTests: XCTestCase {
    private let appBundle = Bundle(for: AppModel.self)

    func testCatalogHasGuideForEveryMetalSpecies() {
        let catalog = MetalInsectCatalog.load(bundle: appBundle)
        XCTAssertEqual(catalog.insects.count, 63)
        XCTAssertEqual(catalog.guides.count, catalog.insects.count)
        XCTAssertTrue(catalog.insects.allSatisfy { catalog.guides[$0.id] != nil })
    }

    func testEveryCatalogModelDecodesWithGeometryAndAnchors() throws {
        let catalog = MetalInsectCatalog.load(bundle: appBundle)
        var totalParts = 0
        for species in catalog.insects {
            let asset = try MetalInsectAsset.load(speciesID: species.id, bundle: appBundle)
            XCTAssertFalse(asset.parts.isEmpty, species.id)
            XCTAssertFalse(asset.anchors.isEmpty, species.id)
            XCTAssertGreaterThan(asset.parts.reduce(0) { $0 + $1.indexCount }, 0, species.id)
            totalParts += asset.parts.count
        }
        XCTAssertLessThan(totalParts, 1_000, "Material batching regression increased native draw-call budget")
    }

    func testBatchedPartIndicesStayWithinTheirVertexBuffer() throws {
        let catalog = MetalInsectCatalog.load(bundle: appBundle)
        for species in catalog.insects {
            let asset = try MetalInsectAsset.load(speciesID: species.id, bundle: appBundle)
            for part in asset.parts {
                let vertexCount = part.vertices.count / (6 * MemoryLayout<Float>.size)
                part.indices.withUnsafeBytes { bytes in
                    for offset in stride(from: 0, to: bytes.count, by: MemoryLayout<UInt32>.size) {
                        let index = bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self)
                        XCTAssertLessThan(Int(index), vertexCount, "\(species.id)/\(part.name)")
                    }
                }
            }
        }
    }

    func testBilingualCatalogsRetainRelatedSpeciesReferences() {
        let chinese = MetalInsectCatalog.load(language: .zh, bundle: appBundle)
        let english = MetalInsectCatalog.load(language: .en, bundle: appBundle)

        XCTAssertEqual(chinese.insects.map(\.id), english.insects.map(\.id))
        XCTAssertTrue(chinese.insects.allSatisfy { !$0.relatives.isEmpty })
        XCTAssertTrue(english.insects.allSatisfy { !$0.relatives.isEmpty })
        XCTAssertTrue(english.insects.contains { species in
            species.relatives.contains { relative in english.insects.contains(where: { $0.name == relative }) }
        })
    }

    func testEverySupportedLanguageHasACompleteCatalogAndGuideSet() {
        let languages: [MetalInsectCatalog.Language] = [.zh, .zhHant, .en, .ja, .ko, .es, .ar]
        let referenceIDs = MetalInsectCatalog.load(language: .en, bundle: appBundle).insects.map(\.id)

        for language in languages {
            let catalog = MetalInsectCatalog.load(language: language, bundle: appBundle)
            XCTAssertEqual(catalog.language, language, "\(language.rawValue) catalog failed to load")
            XCTAssertEqual(catalog.insects.map(\.id), referenceIDs, "\(language.rawValue) species order changed")
            XCTAssertEqual(catalog.guides.count, referenceIDs.count, "\(language.rawValue) guide count")
            XCTAssertTrue(catalog.insects.allSatisfy { !$0.name.isEmpty && !$0.summary.isEmpty && catalog.guides[$0.id] != nil }, "\(language.rawValue) missing localized content")
            XCTAssertTrue(catalog.guides.values.allSatisfy { !$0.lesson.isEmpty && !$0.quiz.isEmpty && !$0.habitat.body.isEmpty }, "\(language.rawValue) incomplete guide")
        }
    }

    func testCuratedRealPhotoReferencesAreSafeAndBilingual() {
        let chinese = MetalInsectCatalog.load(language: .zh, bundle: appBundle)
        let english = MetalInsectCatalog.load(language: .en, bundle: appBundle)
        let chineseURLs = Dictionary(uniqueKeysWithValues: chinese.insects.map { ($0.id, $0.photoURL?.absoluteString) })
        let englishURLs = Dictionary(uniqueKeysWithValues: english.insects.map { ($0.id, $0.photoURL?.absoluteString) })
        let references = chinese.insects.compactMap(\.photoURL)

        XCTAssertEqual(chineseURLs, englishURLs)
        XCTAssertEqual(references.count, 61)
        XCTAssertTrue(references.allSatisfy {
            $0.scheme == "https" && $0.host == "www.inaturalist.org" && $0.path.hasPrefix("/taxa/")
        })
        XCTAssertNil(chineseURLs["blister-beetle"] ?? nil)
        XCTAssertNil(chineseURLs["assassin-bug"] ?? nil)
    }
}
