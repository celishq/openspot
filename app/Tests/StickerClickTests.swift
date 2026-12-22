@testable import OpenspotCore
import XCTest

final class StickerClickTests: XCTestCase {
    func testAClickHoldsATurnedStickerInItsFrameAndOnItsCloseCornerOnly() {
        let room = CGSize(width: 200, height: 200)
        var sticker = SkinSticker(picture: URL(fileURLWithPath: "/pin.png"), x: 0.5, y: 0.5, size: 40)
        let place = sticker.places[0]
        XCTAssertTrue(sticker.holds(CGPoint(x: 100, y: 100), at: place, in: room, corner: 10))
        XCTAssertTrue(sticker.holds(CGPoint(x: 126, y: 74), at: place, in: room, corner: 10))
        XCTAssertFalse(sticker.holds(CGPoint(x: 74, y: 74), at: place, in: room, corner: 10))
        XCTAssertFalse(sticker.holds(CGPoint(x: 126, y: 74), at: place, in: room))

        sticker.rotation = 90
        XCTAssertTrue(sticker.holds(CGPoint(x: 126, y: 126), at: place, in: room, corner: 10))
        XCTAssertFalse(sticker.holds(CGPoint(x: 126, y: 74), at: place, in: room, corner: 10))
    }
}
