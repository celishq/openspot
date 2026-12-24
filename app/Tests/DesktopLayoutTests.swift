import XCTest
@testable import OpenspotCore

final class DesktopLayoutTests: XCTestCase {
    private let main = DesktopScreen(id: "main", area: CGRect(x: 100, y: 80, width: 1400, height: 800))
    private let side = DesktopScreen(id: "side", area: CGRect(x: 1600, y: 0, width: 1000, height: 700))

    private func card(_ id: String, _ size: SpotSize = .small, on display: String? = nil, _ row: Int = 0, _ column: Int = 0) -> DesktopCard {
        DesktopCard(id: id, size: size, place: display.map { DesktopPlace(display: $0, cell: PanelCell(row: row, column: column)) })
    }

    private func moved(_ cards: [DesktopCard], by places: [String: DesktopPlace]) -> [DesktopCard] {
        cards.map { DesktopCard(id: $0.id, size: $0.size, place: places[$0.id] ?? $0.place) }
    }

    func testCardsFillTheFreeCellsFromTheBottomLeftAndNeverOverlap() throws {
        let frames = DesktopLayout(screens: [main], cards: [card("a", .large), card("b", .wide), card("c")]).frames

        let first = try XCTUnwrap(frames["a"])
        XCTAssertEqual(first.origin, CGPoint(x: main.area.minX + SpotTokens.desktopMargin, y: main.area.minY + SpotTokens.desktopMargin))
        XCTAssertEqual(first.size, CGSize(width: SpotTokens.width(columns: SpotSize.large.columns), height: SpotTokens.height(rows: SpotSize.large.rows)))
        XCTAssertEqual(frames.count, 3)
        for (id, frame) in frames {
            XCTAssertTrue(main.area.contains(frame), id)
            for (other, place) in frames where other != id { XCTAssertFalse(frame.intersects(place), "\(id) over \(other)") }
        }
    }

    func testACardWithNoRoomIsLeftOut() {
        let side = SpotTokens.cell + 2 * SpotTokens.desktopMargin
        let screen = DesktopScreen(id: "main", area: CGRect(x: 0, y: 0, width: side, height: side))

        XCTAssertEqual(Set(DesktopLayout(screens: [screen], cards: [card("big", .large), card("a"), card("b")]).frames.keys), ["a"])
    }

    func testADroppedCardSnapsToTheNearestCellsAndTheOthersStay() throws {
        let cards = [card("a"), card("b")]
        let layout = DesktopLayout(screens: [main, side], cards: cards)
        let start = try XCTUnwrap(layout.frames["a"])

        let places = try XCTUnwrap(layout.moved("a", to: start.offsetBy(dx: 3 * (SpotTokens.cell + SpotTokens.columnGap) + 9, dy: 2 * (SpotTokens.cell + SpotTokens.rowGap) - 9)))

        XCTAssertEqual(places["a"], DesktopPlace(display: "main", cell: PanelCell(row: 2, column: 3)))
        XCTAssertEqual(DesktopLayout(screens: [main, side], cards: moved(cards, by: places)).frames["b"], layout.frames["b"])
    }

    func testACardThatGrowsMovesTheCardInItsWayAndOneThatCannotFitStays() throws {
        let cards = [card("a", on: "main", 0, 0), card("b", on: "main", 0, 1)]
        let layout = DesktopLayout(screens: [main], cards: cards)
        let small = try XCTUnwrap(layout.frames["a"])
        let wide = CGRect(origin: small.origin, size: CGSize(width: SpotTokens.width(columns: 2), height: small.height))

        let places = try XCTUnwrap(layout.moved("a", to: wide, size: .wide))

        XCTAssertEqual(places["a"]?.cell, PanelCell(row: 0, column: 0))
        XCTAssertNotEqual(places["b"]?.cell, PanelCell(row: 0, column: 1))
        let tight = DesktopScreen(id: "main", area: CGRect(x: 0, y: 0, width: 110, height: 110))
        XCTAssertNil(DesktopLayout(screens: [tight], cards: [card("a")]).moved("a", to: wide, size: .wide))
    }

    func testACardDroppedOnAnotherTakesItsPlaceAndNoneIsLost() throws {
        let cards = [card("a", on: "main", 0, 0), card("b", on: "main", 0, 4)]
        let layout = DesktopLayout(screens: [main], cards: cards)

        let places = try XCTUnwrap(layout.moved("a", to: try XCTUnwrap(layout.frames["b"])))
        let frames = DesktopLayout(screens: [main], cards: moved(cards, by: places)).frames

        XCTAssertEqual(frames["a"], layout.frames["b"])
        XCTAssertEqual(frames.count, 2)
        XCTAssertNotEqual(frames["a"], frames["b"])
    }

    func testACardGoesToTheDisplayItIsDroppedOnWaitsWhenThatLeavesAndComesBackWithIt() throws {
        let cards = [card("a"), card("b")]
        let layout = DesktopLayout(screens: [main, side], cards: cards)
        let places = try XCTUnwrap(layout.moved("a", to: CGRect(x: 1900, y: 300, width: SpotTokens.cell, height: SpotTokens.cell)))
        XCTAssertEqual(places["a"]?.display, "side")
        let next = moved(cards, by: places)
        let home = try XCTUnwrap(DesktopLayout(screens: [main, side], cards: next).frames["a"])
        XCTAssertTrue(side.area.contains(home))

        let alone = DesktopLayout(screens: [main], cards: next)
        XCTAssertTrue(main.area.contains(try XCTUnwrap(alone.frames["a"])))
        let meanwhile = moved(next, by: try XCTUnwrap(alone.moved("b", to: try XCTUnwrap(alone.frames["b"]).offsetBy(dx: 400, dy: 0))))

        XCTAssertEqual(DesktopLayout(screens: [main, side], cards: meanwhile).frames["a"], home)
    }

    func testAPlaceReadsTheTextItWrites() {
        let place = DesktopPlace(display: "37D8832A-2D66", cell: PanelCell(row: 2, column: 11))

        XCTAssertEqual(DesktopPlace(text: place.text), place)
        XCTAssertNil(DesktopPlace(text: "37D8832A 2"))
        XCTAssertNil(DesktopPlace(text: ""))
    }
}
