import CoreGraphics
import ImageIO
import XCTest
@testable import InsectWorld

final class InsectPhotoPipelineTests: XCTestCase {
    func testInvalidDataIsRejected() {
        XCTAssertNil(InsectPhotoPipeline.prepare(Data([0x00, 0x01, 0x02])))
    }

    func testValidImageIsDownsampledAndEncoded() throws {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let context = try XCTUnwrap(CGContext(
            data: nil,
            width: 320,
            height: 240,
            bitsPerComponent: 8,
            bytesPerRow: 320 * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(red: 0.2, green: 0.5, blue: 0.3, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 320, height: 240))
        let image = try XCTUnwrap(context.makeImage())
        let output = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))

        let prepared = try XCTUnwrap(InsectPhotoPipeline.prepare(output as Data, maxPixelSize: 96))
        let source = try XCTUnwrap(CGImageSourceCreateWithData(prepared as CFData, nil))
        let decoded = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertLessThanOrEqual(max(decoded.width, decoded.height), 96)
    }
}
