import XCTest
@testable import OpenspotCore

@MainActor
final class LibraryCanvasTests: PanelCase {
    private var defaultPane: CGSize {
        CGSize(width: LibraryColumns.paneWidths.lowerBound, height: SpotTokens.libraryPanelSize.height + SpotTokens.libraryTop + SpotTokens.libraryMargin)
    }

    private var sixtyPercentPane: CGRect {
        CGRect(x: 0, y: 0, width: 0.6 * SpotTokens.width(columns: 8) + 2 * SpotTokens.libraryMargin, height: 900)
    }

    private func panel(columns: Int) -> CGSize {
        CGSize(width: SpotTokens.width(columns: columns), height: SpotTokens.libraryPanelSize.height)
    }

    func testFitShowsFourColumnsWholeAndShrinksSixAndEightToFitWhole() {
        let scales = [4, 6, 8].map { LibraryCanvas(pane: defaultPane, panel: panel(columns: $0)).fit }

        XCTAssertEqual(scales[0], 1)
        XCTAssertEqual(scales[1], (defaultPane.width - 2 * SpotTokens.libraryMargin) / SpotTokens.width(columns: 6), accuracy: 0.001)
        XCTAssertEqual(scales[1], 0.66, accuracy: 0.01)
        XCTAssertEqual(scales[2], (defaultPane.width - 2 * SpotTokens.libraryMargin) / SpotTokens.width(columns: 8), accuracy: 0.001)
        XCTAssertFalse(LibraryCanvas(pane: defaultPane, panel: panel(columns: 8)).scrollsAcross)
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
        model.keepCanvas(pane: sixtyPercentPane)
        XCTAssertEqual(model.library.scale, 0.6)
        let origin = model.library.panelOrigin
        XCTAssertEqual(origin, CGPoint(x: corner.x - SpotTokens.halo * 0.6, y: corner.y - SpotTokens.halo * 0.6))
        let cell = PanelCell(row: 1, column: 5)
        let panel = SpotTokens.panelOrigin(scrollOffset: model.panelScroll)
        let rect = cell.rect
        let inWindow = CGPoint(x: origin.x + (panel.x + rect.midX) * 0.6, y: origin.y + (panel.y + rect.midY) * 0.6)

        model.dragItem("wide", to: model.library.panelPoint(of: inWindow))

        XCTAssertEqual(Set(model.library.session.light.cells), [cell, PanelCell(row: 1, column: 6)])
    }

    func testAZoomPastTheFitScrollsContentOfThePanelSizeTimesTheZoom() {
        let size = panel(columns: 4)
        let fit = LibraryCanvas(pane: defaultPane, panel: size)
        let full = LibraryCanvas(pane: CGSize(width: 300, height: 500), panel: size, zoom: .full)
        let margins = 2 * SpotTokens.libraryMargin

        XCTAssertFalse(fit.scrollsAcross || fit.scrollsDown)
        XCTAssertEqual(full.content, CGSize(width: size.width + margins, height: size.height + SpotTokens.libraryTop + SpotTokens.libraryMargin))
        XCTAssertEqual(LibraryCanvas(pane: defaultPane, panel: size, zoom: .threeQuarters).content.width, size.width * 0.75 + margins, accuracy: 0.001)
        XCTAssertTrue(full.scrollsAcross)
        XCTAssertTrue(full.scrollsDown)
    }

    private func arrangeEight() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()
        model.set(columns: 8)
        model.keepCanvas(pane: sixtyPercentPane)
    }

    private func press(_ name: String) {
        _ = model.handleKey(ActionKey(name: name, isCommand: true), editing: .none)
    }

    func testTheZoomKeysStepThroughTheZoomsAndCommandZeroFits() async throws {
        try await arrangeEight()
        XCTAssertEqual(model.library.scale, 0.6)

        press("=")
        XCTAssertEqual(model.library.scale, 0.75)
        press("=")
        XCTAssertEqual(model.library.scale, 1)
        press("=")
        XCTAssertEqual(model.library.scale, 1)
        press("-")
        XCTAssertEqual(model.library.scale, 0.75)
        press("-")
        XCTAssertEqual(model.library.scale, 0.5)
        press("0")
        XCTAssertEqual(model.library.keptColumns.zoom, .fit)
        XCTAssertEqual(model.library.scale, 0.6)
    }

    func testAZoomPressIsOnePlainUpdateThatTellsTheReadersOfTheScale() async throws {
        try await arrangeEight()
        host.motions = []
        nonisolated(unsafe) var isScaleTold = false
        nonisolated(unsafe) var isListTold = false
        withObservationTracking { _ = model.library.scale } onChange: { isScaleTold = true }
        withObservationTracking {
            _ = model.library.items
            _ = model.library.shownColumns.pane
        } onChange: { isListTold = true }

        model.zoomCanvas(.full)

        XCTAssertTrue(isScaleTold)
        XCTAssertFalse(isListTold)
        XCTAssertEqual(host.motions, [])
    }

    func testFitStaysFitWhenThePaneResizesAndTheZoomLastsWithTheColumns() async throws {
        try await arrangeEight()
        model.keepCanvas(pane: CGRect(x: 0, y: 0, width: 500, height: 900))
        XCTAssertEqual(model.library.scale, (500 - 2 * SpotTokens.libraryMargin) / SpotTokens.panelWidth, accuracy: 0.001)

        model.zoomCanvas(.threeQuarters)
        model.keepCanvas(pane: CGRect(x: 0, y: 0, width: 420, height: 900))
        XCTAssertEqual(model.library.scale, 0.75)
        model.endArranging(moving: false)
        relaunch()
        await model.reload()
        model.arrange()

        XCTAssertEqual(model.library.keptColumns.zoom, .threeQuarters)
    }
}
