import XCTest
@testable import OpenspotCore

final class CardPlacesTests: XCTestCase {
    private let panel = PanelLayout(columns: 4, rows: 7)

    private func spots(first rows: Int) -> [PanelSpot] {
        (0..<7).map { PanelSpot(size: .strip, cell: PanelCell(row: $0, column: 0), rows: $0 == 0 ? rows : nil) }
    }

    func testACardThatGrowsMovesTheShownPlacesAndNoOwnPlace() {
        let places = CardPlaces(of: spots(first: 3), in: panel, isArranging: false)

        XCTAssertEqual(places.own.map(\.row), Array(0..<7))
        XCTAssertEqual(places.shown.map(\.row), [0] + (3..<9))
    }

    func testAnEmptyCardKeepsItsOwnPlaceAndShowsNowhere() {
        let places = CardPlaces(of: spots(first: 0), in: panel, isArranging: false)

        XCTAssertEqual(places.own.map(\.index), Array(0..<7))
        XCTAssertEqual(places.shown.map(\.index), Array(1..<7))
        XCTAssertEqual(places.shown.map(\.row), Array(0..<6))
    }

    func testArrangeShowsEachCardAtItsOwnPlace() {
        for rows in [0, 1, 3] {
            let places = CardPlaces(of: spots(first: rows), in: panel, isArranging: true)

            XCTAssertEqual(places.shown, places.own)
        }
    }
}
