import XCTest
@testable import InsectWorld

final class FieldKeyTests: XCTestCase {
    private let catalog = MetalInsectCatalog.load()

    func testEveryCatalogSpeciesHasTraitsWithKnownAnswers() {
        for species in catalog.insects {
            let traits = try? XCTUnwrap(FieldKey.traits[species.id], "missing traits for \(species.id)")
            for question in FieldKey.Question.allCases {
                let allowed = Set(FieldKey.answerOrder[question] ?? [])
                let values = traits?.values(for: question) ?? []
                XCTAssertTrue(values.isSubset(of: allowed), "\(species.id) \(question): \(values.subtracting(allowed))")
            }
        }
        XCTAssertEqual(Set(FieldKey.traits.keys), Set(catalog.insects.map(\.id)), "no stale ids in the trait table")
    }

    /// 按每个物种自己的特征作答（多值时分别试第一个和最后一个），都必须能把它缩到 3 种以内且不排除它。
    func testEverySpeciesCanBeNarrowedToThreeOrFewer() {
        for species in catalog.insects {
            for pickLast in [false, true] {
                var key = FieldKey(speciesIDs: catalog.insects.map(\.id))
                var steps = 0
                while let question = key.nextQuestion, steps < 10 {
                    steps += 1
                    let values = (FieldKey.traits[species.id]?.values(for: question) ?? []).sorted()
                    guard let pick = pickLast ? values.last : values.first else {
                        key.skip(question)
                        continue
                    }
                    XCTAssertTrue(key.options(for: question).contains(pick), "\(species.id): option \(pick) not offered for \(question)")
                    key.answer(question, with: pick)
                }
                XCTAssertTrue(key.candidates.contains(species.id), "\(species.id) was excluded by its own traits")
                XCTAssertLessThanOrEqual(key.candidates.count, FieldKey.resultThreshold, "\(species.id): \(key.candidates)")
            }
        }
    }

    func testOptionsOnlyListAnswersPresentAmongCandidates() {
        var key = FieldKey(speciesIDs: catalog.insects.map(\.id))
        key.answer(.wings, with: "scaly")
        XCTAssertEqual(Set(key.options(for: .mouth)), ["siphon"], "butterflies and moths only: no jaws or beaks offered")
        XCTAssertFalse(key.options(for: .special).contains("horns"))
    }

    func testUnknownTraitDoesNotExcludeASpecies() {
        var key = FieldKey(speciesIDs: catalog.insects.map(\.id))
        key.answer(.mouth, with: "siphon")
        XCTAssertTrue(key.candidates.contains("silk-moth"), "silk moth adults don't feed; an empty mouth trait must not exclude it")
    }

    func testSkipUndoAndReset() {
        var key = FieldKey(speciesIDs: catalog.insects.map(\.id))
        let all = key.candidates.count
        let first = try? XCTUnwrap(key.nextQuestion)
        key.skip(first!)
        XCTAssertNotEqual(key.nextQuestion, first, "a skipped question is not asked again")
        XCTAssertEqual(key.candidates.count, all)
        key.answer(.wings, with: "hard")
        XCTAssertLessThan(key.candidates.count, all)
        key.undo()
        XCTAssertNil(key.answers[.wings])
        key.reset()
        XCTAssertTrue(key.history.isEmpty)
        XCTAssertEqual(key.candidates.count, all)
    }

    func testEveryAnswerHasReadableTextInChineseAndEnglish() {
        for question in FieldKey.Question.allCases {
            for answer in FieldKey.answerOrder[question] ?? [] {
                for language in [AppLanguage.zhHans, .en] {
                    XCTAssertNotEqual(FieldKeyText.answer(question, answer, language: language), answer, "\(question).\(answer) has no \(language) text")
                }
            }
        }
    }
}
