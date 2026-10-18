import MetalKit
import XCTest
@testable import InsectWorld

@MainActor
final class MetalInsectViewTests: XCTestCase {
    func testMetalCanvasExposesKeyboardCameraShortcuts() {
        let canvas = MetalCanvasView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        let inputs = Set(canvas.keyCommands?.compactMap(\.input) ?? [])

        XCTAssertTrue(canvas.canBecomeFirstResponder)
        XCTAssertTrue(inputs.contains(UIKeyCommand.inputLeftArrow))
        XCTAssertTrue(inputs.contains(UIKeyCommand.inputRightArrow))
        XCTAssertTrue(inputs.contains(UIKeyCommand.inputUpArrow))
        XCTAssertTrue(inputs.contains(UIKeyCommand.inputDownArrow))
        XCTAssertTrue(inputs.contains("+"))
        XCTAssertTrue(inputs.contains("-"))
        XCTAssertTrue(inputs.contains("0"))
    }
}

@MainActor
final class MetalInsectRendererSelectionTests: XCTestCase {
    /// 加载 B 途中点回 A：画面最终必须停在 A，而不是等 B 加载完被它顶掉。
    func testReselectingCurrentSpeciesCancelsPendingLoad() async throws {
        let view = MTKView(frame: CGRect(x: 0, y: 0, width: 64, height: 64), device: MTLCreateSystemDefaultDevice())
        let renderer = try XCTUnwrap(MetalInsectRenderer(view: view))

        renderer.select(speciesID: "ladybird", hotspots: [])
        try await waitUntil { renderer.currentSpeciesID == "ladybird" }

        renderer.select(speciesID: "monarch-butterfly", hotspots: [])
        renderer.select(speciesID: "ladybird", hotspots: [])

        // 给被取消的那次加载足够时间：没取消的话它会在这段时间里装上来
        try await Task.sleep(for: .seconds(2))
        XCTAssertEqual(renderer.currentSpeciesID, "ladybird")
    }

    private func waitUntil(timeout: Duration = .seconds(10), _ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + timeout
        while !condition() {
            guard ContinuousClock.now < deadline else { return XCTFail("condition not met in time") }
            try await Task.sleep(for: .milliseconds(50))
        }
    }
}
