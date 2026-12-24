import XCTest
@testable import OpenspotCore

final class OpenRowsTests: XCTestCase {
    private let panel = PanelLayout()

    private func strips(_ rows: Int) -> [SpotPlacement] {
        panel.place((0..<rows).map { PanelSpot(size: .strip, cell: PanelCell(row: $0, column: 0)) })
    }

    func testAFullPanelOpensOneFreeRowUnderItsLastCardUpToTheMostRows() {
        XCTAssertEqual(OpenRows(in: panel, under: strips(3)).count, 7)
        XCTAssertEqual(OpenRows(in: panel, under: strips(7)).count, 8)
        XCTAssertEqual(OpenRows(in: panel, under: strips(12)).count, 13)
        XCTAssertEqual(OpenRows(in: panel, under: strips(14)).count, 14)
        XCTAssertEqual(strips(40).count, 14)
    }

    func testACardOfTwoRowsOpensRoomForBoth() {
        XCTAssertEqual(OpenRows(in: panel, under: strips(7), for: .square).count, 9)
    }

    func testTheRowsHoldStillWhileTheCardsMoveAndTheFreeCellsFollow() {
        let open = OpenRows(in: panel, under: strips(7))

        let moved = open.around(strips(5))

        XCTAssertEqual(moved.count, open.count)
        XCTAssertEqual(Set(moved.freeCells.map(\.row)), [5, 6, 7])
    }
}
