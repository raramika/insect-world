import XCTest
@testable import InsectWorld

final class MetalAssetTests: XCTestCase {
    private let appBundle = Bundle(for: AppModel.self)

    func testExpansionThumbnailsAndLifetimeAccessPolicy() throws {
        let bundle = Bundle(for: AppModel.self)
        let languages: [MetalInsectCatalog.Language] = [.zh, .en, .ja, .ko, .es, .ar, .zhHant]
        XCTAssertEqual(PremiumCatalogPolicy.starterSpecies.count, 30)
        let expansion = [
            "mayfly": ["forewing", "hindwing", "tail"],
            "silverfish": ["tail", "abdomen", "thorax"],
            "western-flower-thrips": ["fringe", "forewing", "eye"],
            "human-flea": ["head", "abdomen", "hindleg"],
            "stonefly": ["forewing", "tail", "antenna"],
            "snow-scorpionfly": ["rostrum", "wing", "antenna"],
            "greenhouse-whitefly": ["forewing", "eye", "antenna"],
            "booklouse": ["head", "antenna", "abdomen"],
            "bristletail": ["thorax", "tail", "eye"],
            "black-soldier-fly": ["forewing", "haltere", "abdomen"],
            "bedbug": ["thorax", "wing", "abdomen"],
            "brown-marmorated-stink-bug": ["antenna", "scutellum", "abdomen"],
            "oval-water-scorpion": ["foreleg", "forewing", "siphon"],
            "white-plume-moth": ["forewing", "hindwing", "fringe"],
            "giraffe-weevil": ["prothorax", "head", "elytra"],
            "marked-antlion": ["antenna", "forewing", "hindwing"],
            "firebug": ["thorax", "scutellum", "forewing"],
            "dark-edged-bee-fly": ["proboscis", "forewing", "haltere"],
            "european-stag-beetle": ["mandible", "antenna", "elytra"],
            "european-peacock": ["forewing", "hindwing", "eyespot"],
            "banded-demoiselle": ["forewing", "hindwing", "wingBand"],
            "red-assassin-bug": ["rostrum", "forewing", "abdomen"],
            "asian-lady-beetle": ["pronotum", "elytra", "spots"],
            "red-and-black-froghopper": ["pronotum", "forewing", "wingBand"],
            "common-scorpionfly": ["rostrum", "tail", "forewing"],
            "european-hornet": ["thorax", "waist", "abdomen"],
            "european-mantis": ["prothorax", "foreleg", "coxaMark"],
            "rosalia-longicorn": ["antenna", "elytra", "spots"],
            "common-backswimmer": ["forewing", "hindleg", "abdomen"],
            "deaths-head-hawkmoth": ["skullMark", "forewing", "hindwing"]
        ]
        for (id, anchors) in expansion {
            XCTAssertTrue(PremiumCatalogPolicy.requiresCatalogUnlock(speciesID: id))
            XCTAssertNotNil(bundle.url(forResource: "specimen-\(id)", withExtension: "jpg"))
            for language in languages {
                let guide = try XCTUnwrap(MetalInsectCatalog.load(language: language, bundle: bundle).guides[id])
                XCTAssertEqual(guide.lesson.count, 3)
                XCTAssertEqual(guide.lesson.compactMap(\.anchor), anchors, "\(language.rawValue): \(id)")
                XCTAssertEqual(guide.quiz.count, 2)
            }
        }
    }

    func testCatalogHasGuideForEveryMetalSpecies() {
        let catalog = MetalInsectCatalog.load(bundle: appBundle)
        XCTAssertEqual(catalog.insects.count, 93)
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
        for catalog in [chinese, english] {
            let orders = Dictionary(grouping: catalog.insects, by: \.order)
            XCTAssertTrue(catalog.insects.allSatisfy {
                !$0.relatives.isEmpty || orders[$0.order]?.count == 1
            })
        }
        XCTAssertTrue(english.insects.contains { species in
            species.relatives.contains { relative in english.insects.contains(where: { $0.name == relative }) }
        })
    }

    func testEverySupportedLanguageHasACompleteCatalogAndGuideSet() {
        let languages: [MetalInsectCatalog.Language] = [.zh, .zhHant, .en, .fr, .de, .ja, .ko, .es, .ar]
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
        XCTAssertEqual(references.count, 91)
        XCTAssertTrue(references.allSatisfy {
            $0.scheme == "https" && $0.host == "www.inaturalist.org" && $0.path.hasPrefix("/taxa/")
        })
        XCTAssertNil(chineseURLs["blister-beetle"] ?? nil)
        XCTAssertNil(chineseURLs["assassin-bug"] ?? nil)
    }
}
