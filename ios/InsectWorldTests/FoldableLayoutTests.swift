import SwiftUI
import XCTest
@testable import InsectWorld

/// iPhone Duo 折叠/展开相关：根布局只在前台切换，编辑中的状态放在 AppModel 里跨视图重建保留。
@MainActor
final class FoldableLayoutTests: XCTestCase {
    // MARK: RootLayoutState

    func testFirstObservedSizeClassIsAppliedEvenBeforeTheSceneIsActive() {
        var layout = RootLayoutState()
        layout.observe(.regular, isActive: false)
        XCTAssertEqual(layout.resolved(environment: .compact), .regular)
    }

    func testTransientCompactWhileInBackgroundIsIgnoredUntilActive() {
        var layout = RootLayoutState()
        layout.observe(.regular, isActive: true)

        // 进后台：系统临时报 compact，又报回 regular
        layout.observe(.compact, isActive: false)
        XCTAssertEqual(layout.resolved(environment: .compact), .regular, "后台的临时值不能切换根布局")
        layout.observe(.regular, isActive: false)

        layout.becameActive(current: .regular)
        XCTAssertEqual(layout.resolved(environment: .regular), .regular)
        XCTAssertNil(layout.pending)
    }

    func testRealChangeWhileInBackgroundIsAppliedOnReturn() {
        var layout = RootLayoutState(initial: .regular)
        layout.observe(.compact, isActive: false)
        XCTAssertEqual(layout.resolved(environment: .compact), .regular)

        layout.becameActive(current: .compact)
        XCTAssertEqual(layout.resolved(environment: .compact), .compact)
    }

    func testFoldWhileActiveSwitchesImmediately() {
        var layout = RootLayoutState(initial: .regular)
        layout.observe(.compact, isActive: true)
        XCTAssertEqual(layout.resolved(environment: .compact), .compact)
        layout.observe(.regular, isActive: true)
        XCTAssertEqual(layout.resolved(environment: .regular), .regular)
    }

    func testUnknownSizeClassIsIgnored() {
        var layout = RootLayoutState(initial: .regular)
        layout.observe(nil, isActive: true)
        XCTAssertEqual(layout.resolved(environment: nil), .regular)
        layout.becameActive(current: nil)
        XCTAssertEqual(layout.resolved(environment: nil), .regular)
    }

    func testBackgroundValueIsUsedWhenTheEnvironmentIsStillUnknownOnReturn() {
        var layout = RootLayoutState(initial: .regular)
        layout.observe(.compact, isActive: false)
        layout.becameActive(current: nil)
        XCTAssertEqual(layout.resolved(environment: nil), .compact)
    }

    // MARK: 观察草稿

    private func makeModel() -> (AppModel, () -> Void) {
        let suite = "FoldableLayoutTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let model = AppModel(defaults: defaults)
        return (model, { defaults.removePersistentDomain(forName: suite) })
    }

    func testSightingDraftLivesInTheModelUntilSaved() {
        let (model, cleanup) = makeModel()
        defer { cleanup() }

        model.beginNewSighting(speciesID: "ladybird")
        XCTAssertEqual(model.sightingEdit?.isNew, true)
        model.sightingEdit?.draft.place = "公园池塘边"
        model.sightingEdit?.draft.weather = .sunny

        // 视图树重建后编辑器重新读到的就是这份草稿
        XCTAssertEqual(model.sightingEdit?.draft.place, "公园池塘边")
        XCTAssertTrue(model.sightingEdit?.hasChanges ?? false)
        XCTAssertTrue(model.sightings.sightings(for: "ladybird").isEmpty, "保存前不落库")

        model.saveSightingEdit()
        XCTAssertNil(model.sightingEdit)
        XCTAssertEqual(model.sightings.sightings(for: "ladybird").map(\.place), ["公园池塘边"])
    }

    func testEmptyNewSightingIsNotSaved() {
        let (model, cleanup) = makeModel()
        defer { cleanup() }
        model.beginNewSighting(speciesID: "ladybird")
        model.saveSightingEdit()
        XCTAssertNotNil(model.sightingEdit, "空草稿不保存，编辑器保持打开")
        XCTAssertTrue(model.sightings.sightings(for: "ladybird").isEmpty)
    }

    func testEditingAnExistingSightingIsNotNewAndCancelKeepsTheOriginal() {
        let (model, cleanup) = makeModel()
        defer { cleanup() }
        var sighting = InsectSighting(speciesID: "ladybird")
        sighting.place = "花坛"
        model.sightings.save(sighting)

        model.beginSightingEdit(sighting)
        XCTAssertEqual(model.sightingEdit?.isNew, false)
        model.sightingEdit?.draft.place = "改过的地点"
        model.cancelSightingEdit()

        XCTAssertNil(model.sightingEdit)
        XCTAssertEqual(model.sightings.sighting(id: sighting.id)?.place, "花坛")
    }

    func testCancelRemovesPhotosAddedDuringTheEdit() throws {
        let (model, cleanup) = makeModel()
        defer { cleanup() }
        model.beginNewSighting(speciesID: "ladybird")
        let sightingID = try XCTUnwrap(model.sightingEdit?.id)
        let photo = try model.fieldPhotos.add(data: Data([0x01]), speciesID: "ladybird", sightingID: sightingID)
        model.sightingEdit?.addedPhotoIDs.append(photo.id)
        defer { model.fieldPhotos.removeAll(forSighting: sightingID) }

        model.cancelSightingEdit()
        XCTAssertTrue(model.fieldPhotos.photos(forSighting: sightingID).isEmpty, "取消后不留孤儿照片")
    }

    func testDeleteInEditRemovesTheSighting() {
        let (model, cleanup) = makeModel()
        defer { cleanup() }
        var sighting = InsectSighting(speciesID: "ladybird")
        sighting.note = "七个点"
        model.sightings.save(sighting)

        model.beginSightingEdit(sighting)
        model.deleteSightingInEdit()
        XCTAssertNil(model.sightingEdit)
        XCTAssertNil(model.sightings.sighting(id: sighting.id))
    }

    // MARK: 检索表与图鉴筛选

    func testFieldKeyProgressSurvivesReopeningUntilClosed() throws {
        let (model, cleanup) = makeModel()
        defer { cleanup() }
        model.openFieldKey()
        var key = try XCTUnwrap(model.fieldKey)
        let question = try XCTUnwrap(key.nextQuestion)
        let option = try XCTUnwrap(key.options(for: question).first)
        key.answer(question, with: option)
        model.fieldKey = key

        // 折叠/展开后重新弹出的检索表再次调用 openFieldKey：不能从头开始
        model.openFieldKey()
        XCTAssertEqual(model.fieldKey?.history, [question])

        model.closeFieldKey()
        model.openFieldKey()
        XCTAssertEqual(model.fieldKey?.history, [], "关掉后再开是新的一轮")
    }

    func testCatalogFilterReportsWhetherItFilters() {
        XCTAssertFalse(CatalogFilter().isFiltering)
        XCTAssertFalse(CatalogFilter(query: "   ").isFiltering)
        XCTAssertTrue(CatalogFilter(query: "瓢虫").isFiltering)
        XCTAssertTrue(CatalogFilter(order: "coleoptera").isFiltering)
        XCTAssertEqual(CatalogFilter(query: " qxpc ").trimmedQuery, "qxpc")
    }

    // MARK: 观察台画布

    func testCanvasKeepsItsPhoneHeightAndFitsTheUnfoldedScreen() {
        XCTAssertEqual(MetalExplorerScreen.canvasHeight(visibleHeight: 900, isRegular: false), 400)
        // Duo 内屏可见高度约 590pt：画布让出下方的按钮与提示
        XCTAssertEqual(MetalExplorerScreen.canvasHeight(visibleHeight: 590, isRegular: true), 420)
        XCTAssertEqual(MetalExplorerScreen.canvasHeight(visibleHeight: 1300, isRegular: true), 560)
        XCTAssertEqual(MetalExplorerScreen.canvasHeight(visibleHeight: 300, isRegular: true), 320)
    }
}
