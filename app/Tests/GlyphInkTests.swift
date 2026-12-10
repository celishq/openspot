import CoreGraphics
import XCTest
@testable import OpenspotCore

final class GlyphInkTests: XCTestCase {
    func testAGlyphWhoseInkLeansLeftMovesRightByTheLeanAtTheSizeItIsDrawn() {
        var alpha = [UInt8](repeating: 0, count: 10 * 10)
        for y in 2..<8 { for x in 0..<6 { alpha[y * 10 + x] = 255 } }
        let ink = GlyphInk(alpha: alpha, width: 10, height: 10)

        XCTAssertEqual(ink.centring(in: 20).width, 4, accuracy: 0.001)
        XCTAssertEqual(ink.centring(in: 20).height, 0, accuracy: 0.001)
    }

    func testAWideGlyphTakesItsCentringAtTheWidthItIsFittedTo() {
        var alpha = [UInt8](repeating: 0, count: 20 * 10)
        for y in 0..<6 { for x in 0..<20 { alpha[y * 20 + x] = 255 } }
        let ink = GlyphInk(alpha: alpha, width: 20, height: 10)

        XCTAssertEqual(ink.centring(in: 20).width, 0, accuracy: 0.001)
        XCTAssertEqual(ink.centring(in: 20).height, 2, accuracy: 0.001)
    }

    func testAGlyphWithThinRaysOnOneSideCentresOnItsBodyNotItsEdges() {
        var alpha = [UInt8](repeating: 0, count: 10 * 10)
        for y in 0..<10 { for x in 4..<10 { alpha[y * 10 + x] = 255 } }
        alpha[5 * 10 + 0] = 255
        let ink = GlyphInk(alpha: alpha, width: 10, height: 10)

        XCTAssertLessThan(ink.centring(in: 10).width, -1.5)
    }

    func testAnEmptyGlyphStaysWhereItIs() {
        let ink = GlyphInk(alpha: [UInt8](repeating: 0, count: 4), width: 2, height: 2)

        XCTAssertEqual(ink.centring(in: 20), .zero)
    }
}
