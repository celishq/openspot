import XCTest
@testable import OpenspotCore

final class SpotResizeTests: XCTestCase {
    private let panel = PanelLayout(columns: 4, rows: 7)

    private var start: [SpotPlacement] {
        panel.place([
            PanelSpot(size: .wide, cell: PanelCell(row: 0, column: 0)),
            PanelSpot(size: .wide, cell: PanelCell(row: 0, column: 2)),
            PanelSpot(size: .wide, cell: PanelCell(row: 1, column: 0)),
            PanelSpot(size: .small, cell: PanelCell(row: 1, column: 2))
        ])
    }

    private func corner(of rect: CGRect) -> CGPoint {
        CGPoint(x: rect.maxX, y: rect.maxY)
    }

    func testACardGrownOverOthersPushesThemToTheNextFreeCells() {
        let resize = SpotResize(id: "c", index: 2, placements: start, choices: SpotSize.all, panel: panel)

        XCTAssertEqual(resize.choices, [.wide, .small, .square, .strip, .large])
        XCTAssertEqual(resize.placement(of: .square), SpotPlacement(index: 2, row: 1, column: 0, size: .square))
        XCTAssertEqual(resize.layout(of: .strip)[3], SpotPlacement(index: 3, row: 2, column: 0, size: .small))
        XCTAssertEqual(resize.layout(of: .large)[3], SpotPlacement(index: 3, row: 3, column: 0, size: .small))
    }

    func testThePointerAtItsOwnCornerKeepsTheSize() {
        let resize = SpotResize(id: "c", index: 2, placements: start, choices: SpotSize.all, panel: panel)

        XCTAssertEqual(resize.size, .wide)
        XCTAssertEqual(resize.nearest(to: resize.corner(movedBy: .zero)), .wide)
    }

    func testThePointerPulledDownARowTakesTheSquare() {
        let resize = SpotResize(id: "c", index: 2, placements: start, choices: SpotSize.all, panel: panel)

        let pointer = resize.corner(movedBy: CGSize(width: 0, height: SpotTokens.cell + SpotTokens.rowGap))

        XCTAssertEqual(pointer, corner(of: resize.placement(of: .square)?.rect ?? .zero))
        XCTAssertEqual(resize.nearest(to: pointer), .square)
    }

    func testASizeThatPushesACardOutOfTheFrameIsNoChoice() {
        let full = panel.place((0..<7).map { PanelSpot(size: .strip, cell: PanelCell(row: $0, column: 0)) })
        let resize = SpotResize(id: "a", index: 0, placements: full, choices: [.strip, .large], panel: panel)

        XCTAssertEqual(resize.choices, [.strip])
    }

    func testACardThatOffersOneSizeHasNothingToChoose() {
        let resize = SpotResize(id: "c", index: 2, placements: start, choices: [], panel: panel)

        XCTAssertEqual(resize.choices, [.wide])
        XCTAssertEqual(resize.nearest(to: .zero), .wide)
    }
}
