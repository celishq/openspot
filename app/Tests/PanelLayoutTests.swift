import XCTest
@testable import OpenspotCore

final class PanelLayoutTests: XCTestCase {
    private let layout = PanelLayout(columns: 4, rows: 7)

    func testASpotLiesAtItsCellAndLeavesTheCellsBeforeItEmpty() {
        let placements = layout.place([PanelSpot(size: .small, cell: PanelCell(row: 2, column: 3))])
        XCTAssertEqual(placements, [SpotPlacement(index: 0, row: 2, column: 3, size: .small)])
    }

    func testASpotWithNoCellTakesTheFirstFreeCellThatFitsIt() {
        let placements = layout.place([
            PanelSpot(size: .small, cell: PanelCell(row: 0, column: 1)),
            PanelSpot(size: .wide, cell: nil)
        ])
        XCTAssertEqual(placements.map { [$0.row, $0.column] }, [[0, 1], [0, 2]])
    }

    func testASpotKeepsItsSizeAndNeverGrowsToFillARow() {
        let placements = layout.place([PanelSpot(size: .small, cell: nil), PanelSpot(size: .small, cell: nil)])
        XCTAssertEqual(placements.map(\.size), [.small, .small])
    }

    func testASpotWhoseCellIsTakenGoesToTheNextFreeCellInReadingOrder() {
        let placements = layout.place([
            PanelSpot(size: .square, cell: PanelCell(row: 0, column: 0)),
            PanelSpot(size: .small, cell: PanelCell(row: 1, column: 1))
        ])
        XCTAssertEqual(placements.map { [$0.row, $0.column] }, [[0, 0], [1, 2]])
    }

    func testASpotThatOverhangsTheFrameMovesInsideIt() {
        let placements = layout.place([PanelSpot(size: .wide, cell: PanelCell(row: 0, column: 3))])
        XCTAssertEqual(placements.map { [$0.row, $0.column] }, [[1, 0]])
    }

    func testASpotWithNoRoomIsLeftOut() {
        let spots = (0..<8).map { _ in PanelSpot(size: .large, cell: nil) }
        XCTAssertEqual(layout.place(spots).map(\.index), [0, 1, 2])
    }

    func testThePlacedSpotGoesFirstAndTheSpotsItCoversGiveWay() {
        let spots = [
            PanelSpot(size: .small, cell: PanelCell(row: 0, column: 0)),
            PanelSpot(size: .small, cell: PanelCell(row: 0, column: 1)),
            PanelSpot(size: .square, cell: PanelCell(row: 0, column: 0))
        ]
        let placements = layout.place(spots, first: [2])
        XCTAssertEqual(placements.map { [$0.index, $0.row, $0.column] }, [[0, 0, 2], [1, 0, 3], [2, 0, 0]])
    }

    func testAStoredCellPastTheFrameTakesAFreeCellAndCrashesNothing() {
        let placements = layout.place([PanelSpot(size: .small, cell: PanelCell(row: 9, column: 0)), PanelSpot(size: .small, cell: PanelCell(row: 0, column: 12))])
        XCTAssertEqual(placements.map(\.cell), [PanelCell(row: 0, column: 0), PanelCell(row: 0, column: 1)])
    }

    func testAWiderFrameHoldsMoreColumns() {
        let placements = PanelLayout(columns: 8, rows: 7).place([PanelSpot(size: .large, cell: nil), PanelSpot(size: .large, cell: nil)])
        XCTAssertEqual(placements.map { [$0.row, $0.column] }, [[0, 0], [0, 4]])
    }

    func testASpotKeepsItsSizeWhereItFitsOrOverATakenCellAndAHoleTakesTheLargestSizeThatFits() {
        let cases: [(name: String, others: [PanelSpot], size: SpotSize)] = [
            ("a smaller free hole", [PanelSpot(size: .wide, cell: PanelCell(row: 0, column: 2)), PanelSpot(size: .strip, cell: PanelCell(row: 1, column: 0))], .wide),
            ("room where it fits", [], .square),
            ("over a taken cell", [PanelSpot(size: .small, cell: PanelCell(row: 0, column: 0))], .square)
        ]

        for (name, others, size) in cases {
            XCTAssertEqual(layout.size(of: .square, at: PanelCell(row: 0, column: 0), among: layout.place(others), choices: SpotSize.all), size, name)
        }
    }

    func testTheFreeCellsAreEveryCellNoSpotCovers() {
        let placements = layout.place([PanelSpot(size: .large, cell: nil)])
        let free = layout.freeCells(around: placements)
        XCTAssertEqual(free.count, 4 * 7 - 8)
        XCTAssertFalse(free.contains(PanelCell(row: 1, column: 3)))
        XCTAssertTrue(free.contains(PanelCell(row: 2, column: 0)))
    }

    func testAFullPanelOpensOneFreeRowUnderItsLastCardUpToTheMostRows() {
        let panel = PanelLayout()
        let full = { (rows: Int) in panel.place((0..<rows).map { PanelSpot(size: .strip, cell: PanelCell(row: $0, column: 0)) }) }

        XCTAssertEqual(panel.opened(around: full(3)).rows, 7)
        XCTAssertEqual(panel.opened(around: full(7)).rows, 8)
        XCTAssertEqual(panel.opened(around: full(12)).rows, 13)
        XCTAssertEqual(panel.opened(around: full(28)).rows, 28)
        XCTAssertEqual(full(40).count, 28)
    }

    func testTheCellNearestAPointIsClampedSoTheSpotFitsTheFrame() {
        let cell = layout.cell(near: CGPoint(x: 10_000, y: 10_000), for: .wide)
        XCTAssertEqual(cell, PanelCell(row: 6, column: 2))
    }

    func testAListTakesAsManyRowsAsItsSpotsNeed() {
        let placements = layout.list(Array(repeating: layout.row, count: 9) + [.small])
        XCTAssertEqual(placements.map(\.row), Array(0..<10))
    }

    func testAnEmptyCardTakesNoRoomAndTheRowsUnderItCloseUp() {
        let placements = layout.place([
            PanelSpot(size: .small, cell: PanelCell(row: 0, column: 0)),
            PanelSpot(size: .large, cell: PanelCell(row: 1, column: 0)),
            PanelSpot(size: .strip, cell: PanelCell(row: 3, column: 0))
        ])

        let closed = layout.showing(placements, rows: [1: 0])

        XCTAssertEqual(closed.map(\.index), [0, 2])
        XCTAssertEqual(closed.map(\.row), [0, 1])
    }

    func testAnEmptyCardBesideAnotherKeepsTheRowsItShares() {
        let placements = layout.place([
            PanelSpot(size: .square, cell: PanelCell(row: 0, column: 0)),
            PanelSpot(size: .small, cell: PanelCell(row: 0, column: 2)),
            PanelSpot(size: .strip, cell: PanelCell(row: 2, column: 0))
        ])

        let closed = layout.showing(placements, rows: [0: 0])

        XCTAssertEqual(closed.map(\.index), [1, 2])
        XCTAssertEqual(closed.map(\.row), [0, 1])
    }

    private func rows(_ homes: [SpotPlacement], showing rows: [Int: Int]) -> [[Int]] {
        layout.showing(homes, rows: rows).map { [$0.index, $0.row, $0.size.rows] }
    }

    func testACardThatPrintsMoreRowsMovesTheRowsUnderItDownPastTheLastRowAndLeavesNoneOut() {
        let homes = layout.place((0..<7).map { PanelSpot(size: .strip, cell: PanelCell(row: $0, column: 0)) })

        XCTAssertEqual(rows(homes, showing: [0: 2]), [[0, 0, 2], [1, 2, 1], [2, 3, 1], [3, 4, 1], [4, 5, 1], [5, 6, 1], [6, 7, 1]])
    }

    func testTwoCardsThatGrowEachOpenTheirOwnRows() {
        let homes = layout.place((0..<3).map { PanelSpot(size: .strip, cell: PanelCell(row: $0, column: 0)) })

        XCTAssertEqual(rows(homes, showing: [0: 2, 1: 3]), [[0, 0, 2], [1, 2, 3], [2, 5, 1]])
    }

    func testACardThatGrowsTakesTheFreeRowsUnderItFirst() {
        let homes = layout.place([PanelSpot(size: .strip, cell: PanelCell(row: 0, column: 0)), PanelSpot(size: .strip, cell: PanelCell(row: 2, column: 0))])

        XCTAssertEqual(rows(homes, showing: [0: 2]), [[0, 0, 2], [1, 2, 1]])
        XCTAssertEqual(rows(homes, showing: [0: 3]), [[0, 0, 3], [1, 3, 1]])
    }

    func testTwoCardsOfOneRowThatGrowShareTheRowsTheyOpen() {
        let homes = layout.place([
            PanelSpot(size: .wide, cell: PanelCell(row: 0, column: 0)),
            PanelSpot(size: .wide, cell: PanelCell(row: 0, column: 2)),
            PanelSpot(size: .strip, cell: PanelCell(row: 1, column: 0))
        ])

        XCTAssertEqual(rows(homes, showing: [0: 2, 1: 2]), [[0, 0, 2], [1, 0, 2], [2, 2, 1]])
    }

    func testACardThatPrintsFewerRowsClosesItsGapAndKeepsARowThatAnotherCardShares() {
        let alone = layout.place([PanelSpot(size: .large, cell: PanelCell(row: 0, column: 0)), PanelSpot(size: .strip, cell: PanelCell(row: 2, column: 0))])
        let beside = layout.place([
            PanelSpot(size: .square, cell: PanelCell(row: 0, column: 0)),
            PanelSpot(size: .square, cell: PanelCell(row: 0, column: 2)),
            PanelSpot(size: .strip, cell: PanelCell(row: 2, column: 0))
        ])

        XCTAssertEqual(rows(alone, showing: [0: 1]), [[0, 0, 1], [1, 1, 1]])
        XCTAssertEqual(rows(beside, showing: [0: 1]), [[0, 0, 1], [1, 0, 2], [2, 2, 1]])
    }

    func testACardThatGrowsAboveAnEmptyCardMovesTheRestByItsOwnRowsAlone() {
        let homes = layout.place((0..<3).map { PanelSpot(size: .strip, cell: PanelCell(row: $0, column: 0)) })

        XCTAssertEqual(rows(homes, showing: [0: 2, 1: 0]), [[0, 0, 2], [2, 2, 1]])
        XCTAssertEqual(rows(homes, showing: [0: 0, 1: 2]), [[1, 0, 2], [2, 2, 1]])
    }

    func testTheFreeRowsAPersonLeftStayWhenAnotherCardIsEmpty() {
        let homes = layout.place([0, 1, 4].map { PanelSpot(size: .strip, cell: PanelCell(row: $0, column: 0)) })

        XCTAssertEqual(rows(homes, showing: [0: 0]), [[1, 0, 1], [2, 3, 1]])
    }
}
