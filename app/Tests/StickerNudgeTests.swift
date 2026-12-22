@testable import OpenspotCore
import XCTest

final class StickerNudgeTests: XCTestCase {
    func testAHeldArrowWaitsThenSpeedsUpToItsTop() {
        XCTAssertEqual(StickerNudge.speed(after: 0.1, isFast: false), 0)
        XCTAssertLessThan(StickerNudge.speed(after: 0.3, isFast: false), StickerNudge.speed(after: 0.6, isFast: false))
        XCTAssertEqual(StickerNudge.speed(after: 10, isFast: false), SpotTokens.skinsNudgeTop)
        XCTAssertEqual(StickerNudge.speed(after: 10, isFast: true), SpotTokens.skinsNudgeTop * SpotTokens.skinsNudgeShift)
    }

    func testTwoHeldArrowsMoveDiagonallyAndOppositeArrowsCancel() {
        XCTAssertEqual(StickerNudge.step([.right, .up], length: 2), CGSize(width: 2, height: -2))
        XCTAssertEqual(StickerNudge.step([.left, .right], length: 2), .zero)
        XCTAssertEqual(StickerNudge.arrow(of: 125), .down)
        XCTAssertNil(StickerNudge.arrow(of: 51))
    }
}
