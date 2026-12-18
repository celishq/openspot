import XCTest
@testable import OpenspotCore

@MainActor
final class RowPlacesTests: XCTestCase {
    private let grid = TileLayout(sections: [.init(id: "one", head: 0, tiles: [.init(id: "a", line: 10)])], width: 300, words: TileLayout.Words(title: 16, line: 14))

    func testATileIsFoundFromTheGridsOriginAndOnlyInsideTheBounds() throws {
        let tile = try XCTUnwrap(grid.frame(of: "a"))
        let places = RowPlaces.tiles(grid, origin: CGPoint(x: 10, y: 40), bounds: nil)

        XCTAssertEqual(places.frame(of: "a"), tile.offsetBy(dx: 10, dy: 40))
        XCTAssertEqual(places.id(at: CGPoint(x: tile.midX + 10, y: tile.midY + 40)), "a")
        XCTAssertNil(RowPlaces.tiles(grid, origin: CGPoint(x: 10, y: -900), bounds: CGRect(x: 0, y: 0, width: 900, height: 600)).frame(of: "a"))
    }

    func testAnOutlineRowIsFoundByItsIndexInTheShownRows() {
        let outline = HubOutline(groups: [HubGroup(title: "", items: [HubListItem(id: "a", kind: .page(.general), title: "a", line: "")])])
        let rows = HubListRows(count: { 2 }, index: { $0.y < 20 ? 0 : 1 }, frame: { CGRect(x: 0, y: CGFloat($0) * 20, width: 200, height: 20) })
        let places = RowPlaces.outline(outline, rows: rows)

        XCTAssertEqual(places.id(at: CGPoint(x: 5, y: 25)), "a")
        XCTAssertNil(places.id(at: CGPoint(x: 5, y: 5)))
        XCTAssertEqual(places.frame(of: "a"), CGRect(x: 0, y: 20, width: 200, height: 20))
    }

    func testAHiddenListHasNoPlaces() {
        XCTAssertNil(RowPlaces.hidden.frame(of: "a"))
        XCTAssertNil(RowPlaces.hidden.id(at: .zero))
    }
}
