import XCTest
@testable import OpenspotCore

@MainActor
final class LibraryCanvasTests: PanelCase {
    private var defaultPane: CGSize {
        CGSize(width: LibraryColumns.paneWidths.lowerBound, height: SpotTokens.libraryPanelSize.height + 2 * SpotTokens.libraryMargin)
    }

    private func panel(columns: Int) -> CGSize {
        CGSize(width: SpotTokens.width(columns: columns), height: SpotTokens.libraryPanelSize.height)
    }

    func testFitShowsFourColumnsWholeShrinksSixAndHoldsEightAtTheFloor() {
        let scales = [4, 6, 8].map { LibraryCanvas(pane: defaultPane, panel: panel(columns: $0)).fit }

        XCTAssertEqual(scales[0], 1)
        XCTAssertEqual(scales[1], (defaultPane.width - 2 * SpotTokens.libraryMargin) / SpotTokens.width(columns: 6), accuracy: 0.001)
        XCTAssertEqual(scales[1], 0.66, accuracy: 0.01)
        XCTAssertEqual(scales[2], SpotTokens.libraryCanvasFloor)
        XCTAssertEqual(SpotTokens.libraryCanvasFloor, 0.6)
    }

    func testAPointOfThePaneAtSixtyPercentReachesTheCellUnderIt() async throws {
        try TestSpot(toml: "title = 'Wide'\nsize = 'wide'", body: "").write(to: spots.spotFile("wide"))
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: false, of: "wide") }
        await model.reload()
        model.arrange()
        model.set(columns: 8)
        let corner = CGPoint(x: 900, y: 40)
        model.keepLibrary(window: CGRect(x: 0, y: 0, width: 1400, height: 900))
        model.keepLibraryPanel(corner: corner)
        model.keepCanvas(pane: CGSize(width: 300, height: 900))
        XCTAssertEqual(model.library.scale, 0.6)
        let origin = model.library.panelOrigin
        XCTAssertEqual(origin, CGPoint(x: corner.x - SpotTokens.halo * 0.6, y: corner.y - SpotTokens.halo * 0.6))
        let cell = PanelCell(row: 1, column: 5)
        let panel = SpotTokens.panelOrigin(scrollOffset: model.panelScroll)
        let rect = SpotPlacement(index: 0, row: cell.row, column: cell.column, size: .small).rect
        let inWindow = CGPoint(x: origin.x + (panel.x + rect.midX) * 0.6, y: origin.y + (panel.y + rect.midY) * 0.6)

        model.dragItem("wide", to: model.library.panelPoint(of: inWindow))

        XCTAssertEqual(Set(model.library.session.light.cells), [cell, PanelCell(row: 1, column: 6)])
    }
}
