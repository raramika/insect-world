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
