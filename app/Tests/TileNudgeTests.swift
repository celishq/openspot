import CoreGraphics
import XCTest
@testable import OpenspotCore

final class TileNudgeTests: XCTestCase {
    func testASymbolWithRaysOnOneSideMovesTowardItsBody() {
        let nudge = SpotTokens.pageTileNudge(of: "hand.tap", box: 20)

        XCTAssertLessThan(nudge.width, 0)
        XCTAssertLessThan(nudge.height, 0)
    }

    func testAnEvenSymbolStaysInItsBox() {
        XCTAssertEqual(SpotTokens.pageTileNudge(of: "gearshape", box: 20), .zero)
    }
}
