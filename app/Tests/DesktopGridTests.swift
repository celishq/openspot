import XCTest
@testable import OpenspotCore

final class DesktopGridTests: XCTestCase {
    private let area = CGRect(x: 100, y: 80, width: 1400, height: 800)

    func testCardsFillTheFreeCellsFromTheBottomLeftAndNeverOverlap() throws {
        let grid = DesktopGrid(area: area)
        let cards = [DesktopCard(id: "a", size: .large), DesktopCard(id: "b", size: .wide), DesktopCard(id: "c", size: .small)]

        let frames = grid.frames(of: cards)

        let first = try XCTUnwrap(frames["a"])
        XCTAssertEqual(first.origin, CGPoint(x: area.minX + SpotTokens.desktopMargin, y: area.minY + SpotTokens.desktopMargin))
        XCTAssertEqual(first.size, CGSize(width: SpotTokens.width(columns: SpotSize.large.columns), height: SpotTokens.height(rows: SpotSize.large.rows)))
        XCTAssertEqual(frames.count, 3)
        for (id, frame) in frames {
            XCTAssertTrue(area.contains(frame), id)
            for (other, place) in frames where other != id { XCTAssertFalse(frame.intersects(place), "\(id) over \(other)") }
        }
    }

    func testACardWithNoRoomIsLeftOut() {
        let side = SpotTokens.cell + 2 * SpotTokens.desktopMargin
        let grid = DesktopGrid(area: CGRect(x: 0, y: 0, width: side, height: side))

        let frames = grid.frames(of: [DesktopCard(id: "big", size: .large), DesktopCard(id: "a", size: .small), DesktopCard(id: "b", size: .small)])

        XCTAssertEqual(Set(frames.keys), ["a"])
    }
}
