import XCTest
@testable import OpenspotCore

final class SpotDragTests: XCTestCase {
    private let panel = PanelLayout(columns: 4, rows: 7)
    private let step = SpotTokens.cell + SpotTokens.columnGap

    private func placements(_ spots: [PanelSpot]) -> [SpotPlacement] {
        panel.place(spots)
    }

    func testACardMovedOverAFreeCellTakesItAndTheRestStay() throws {
        let start = placements([PanelSpot(size: .wide, cell: PanelCell(row: 0, column: 0)), PanelSpot(size: .wide, cell: PanelCell(row: 0, column: 2))])
        let drag = SpotDrag(id: "a", index: 0, placements: start, panel: panel, choices: SpotSize.all)

        let moved = try XCTUnwrap(drag.moved(to: drag.cell(movedBy: CGSize(width: 0, height: 3 * step))))

        XCTAssertEqual(moved.layout, [
            SpotPlacement(index: 0, row: 3, column: 0, size: .wide),
            SpotPlacement(index: 1, row: 0, column: 2, size: .wide)
        ])
    }

    func testACardOverAHoleSmallerThanItTakesTheSizeOfTheHole() throws {
        let start = placements([
            PanelSpot(size: .square, cell: PanelCell(row: 2, column: 0)),
            PanelSpot(size: .wide, cell: PanelCell(row: 0, column: 2)),
            PanelSpot(size: .strip, cell: PanelCell(row: 1, column: 0))
        ])
        let drag = SpotDrag(id: "a", index: 0, placements: start, panel: panel, choices: SpotSize.all)

        let moved = try XCTUnwrap(drag.moved(to: PanelCell(row: 0, column: 0)))

        XCTAssertEqual(moved.placement, SpotPlacement(index: 0, row: 0, column: 0, size: .wide))
        XCTAssertEqual(drag.start, .square)
    }

    func testAStripReachesAHoleAtTheLastColumnAndShrinksIntoIt() throws {
        let start = placements([
            PanelSpot(size: .strip, cell: PanelCell(row: 2, column: 0)),
            PanelSpot(size: .wide, cell: PanelCell(row: 0, column: 0)),
            PanelSpot(size: .small, cell: PanelCell(row: 0, column: 2))
        ])
        let drag = SpotDrag(id: "a", index: 0, placements: start, panel: panel, choices: SpotSize.all)

        let cell = drag.cell(movedBy: CGSize(width: 3 * step, height: -2 * (SpotTokens.cell + SpotTokens.rowGap)))
        let moved = try XCTUnwrap(drag.moved(to: cell))

        XCTAssertEqual(moved.placement, SpotPlacement(index: 0, row: 0, column: 3, size: .small))
    }

    func testACardOverATakenCellPushesTheCardThere() throws {
        let start = placements([PanelSpot(size: .small, cell: PanelCell(row: 3, column: 0)), PanelSpot(size: .small, cell: PanelCell(row: 0, column: 0))])
        let drag = SpotDrag(id: "a", index: 0, placements: start, panel: panel, choices: SpotSize.all)

        let moved = try XCTUnwrap(drag.moved(to: PanelCell(row: 0, column: 0)))

        XCTAssertEqual(moved.layout.map(\.cell), [PanelCell(row: 0, column: 0), PanelCell(row: 0, column: 1)])
    }

    func testACardBackOverItsHomeGivesBackTheLayoutItLeft() throws {
        let start = placements([PanelSpot(size: .small, cell: PanelCell(row: 0, column: 0)), PanelSpot(size: .small, cell: PanelCell(row: 0, column: 1))])
        let drag = SpotDrag(id: "a", index: 0, placements: start, panel: panel, choices: SpotSize.all)

        let away = try XCTUnwrap(drag.moved(to: PanelCell(row: 0, column: 1)))
        let back = try XCTUnwrap(away.moved(to: drag.home))

        XCTAssertEqual(back.layout, start)
    }

    func testAPointOnThePanelOrJustPastItHoldsTheDropAndAFarOneDoesNot() {
        let start = placements([PanelSpot(size: .small, cell: PanelCell(row: 6, column: 0))])
        let drag = SpotDrag(id: "a", index: 0, placements: start, panel: panel, choices: SpotSize.all)

        XCTAssertTrue(drag.holds(movedBy: .zero))
        XCTAssertTrue(drag.holds(movedBy: CGSize(width: 0, height: SpotTokens.cell / 4)))
        XCTAssertFalse(drag.holds(movedBy: CGSize(width: 0, height: SpotTokens.cell)))
        XCTAssertFalse(drag.holds(movedBy: CGSize(width: -SpotTokens.cell - 1, height: 0)))
    }
}
