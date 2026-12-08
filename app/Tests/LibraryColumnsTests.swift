import XCTest
@testable import OpenspotCore

@MainActor
final class LibraryColumnsTests: PanelCase {
    func testTheInspectorTakesTwoFifthsOfTheWindowAndTheListTheRest() {
        let columns = LibraryColumns()

        XCTAssertEqual(columns.inspector(in: 1600), 640, accuracy: 0.5)
        XCTAssertEqual(columns.list(in: 1600), 1600 - columns.sidebar - 640 - columns.pane, accuracy: 0.5)
        XCTAssertGreaterThan(columns.inspector(in: 1600), columns.list(in: 1600))
    }

    func testThePanelSitsInThePaneAtTheRightEdgeUnderTheToolbar() {
        let columns = LibraryColumns()
        let origin = columns.panelOrigin(in: 1600, top: 52)

        XCTAssertEqual(origin.x + SpotTokens.halo, 1600 - columns.pane + (columns.pane - SpotTokens.panelWidth) / 2, accuracy: 0.5)
        XCTAssertEqual(origin.y + SpotTokens.halo, 52 + SpotTokens.manageMargin, accuracy: 0.5)
    }

    func testTheColumnWidthsAndTheHiddenPaneLastFromOneLibraryToTheNext() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()

        XCTAssertTrue(model.manage.isPaneShown)
        model.keepColumns(sidebar: 240, list: 410, pane: 380)
        model.togglePane()
        XCTAssertFalse(model.manage.isPaneShown)
        model.endArranging(moving: false)
        relaunch()
        await model.reload()
        model.arrange()

        XCTAssertEqual(model.manage.columns, LibraryColumns(sidebar: 240, list: 410, pane: 380, isPaneShown: false))
        XCTAssertFalse(model.manage.isPaneShown)
    }
}
