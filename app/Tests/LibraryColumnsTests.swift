import XCTest
@testable import OpenspotCore

@MainActor
final class LibraryColumnsTests: PanelCase {
    func testTheDetailsTakeTwoFifthsOfTheWindowAndTheListTheRest() {
        let columns = LibraryColumns()

        XCTAssertEqual(columns.inspector(in: 1600), 640, accuracy: 0.5)
        XCTAssertEqual(columns.list(in: 1600), 1600 - 640 - columns.pane, accuracy: 0.5)
        XCTAssertGreaterThan(columns.inspector(in: 1600), columns.list(in: 1600))
    }

    func testTheListFoldsItsSourceSwitchBeforeItWidensAndTheWindowKeepsNoRoomForIt() {
        XCTAssertLessThan(SpotTokens.manageContentMin, SpotTokens.manageToolbarRoom + 2 * SpotTokens.manageSwitchWidth)
        XCTAssertEqual(SpotTokens.libraryWindowMinSize.width, SpotTokens.libraryPaneWidth + SpotTokens.manageContentMin + SpotTokens.manageInspector)
    }

    func testTheSourceSwitchFoldsWhenTheListHasNoRoomForEachOfItsIconsAndOnlyThen() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()
        let manage = model.manage
        let room = SpotTokens.manageToolbarRoom + CGFloat(manage.places.count) * SpotTokens.manageSwitchWidth
        model.keepColumns(list: room)
        nonisolated(unsafe) var isTold = false
        withObservationTracking { _ = manage.foldsSources } onChange: { isTold = true }

        model.keepColumns(list: room + 40)

        XCTAssertFalse(manage.foldsSources)
        XCTAssertFalse(isTold)
        model.keepColumns(list: SpotTokens.manageContentMin)

        XCTAssertTrue(manage.foldsSources)
        XCTAssertTrue(isTold)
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
        model.keepColumns(list: 410, pane: 380)
        model.togglePane()
        XCTAssertFalse(model.manage.isPaneShown)
        model.endArranging(moving: false)
        relaunch()
        await model.reload()
        model.arrange()

        XCTAssertEqual(model.manage.columns, LibraryColumns(list: 410, pane: 380, isPaneShown: false))
        XCTAssertFalse(model.manage.isPaneShown)
    }

    func testThePanelHoldsFocusWhileTheLibraryOpensWithItsPaneHidden() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()
        model.togglePane()
        model.endArranging()

        model.arrange()

        XCTAssertFalse(model.manage.isPaneShown)
        XCTAssertEqual(host.heldDuringArranges, [true, true])
    }

    func testAStepOfThePaneDividerTellsOnlyTheReaderOfThePanelOriginAndOnlyWhenItMoves() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()
        let manage = model.manage
        manage.keep(panelOrigin: CGPoint(x: 900, y: -14))
        nonisolated(unsafe) var isWindowTold = false
        nonisolated(unsafe) var isOriginTold = false
        withObservationTracking {
            _ = manage.isPaneShown
            _ = manage.place
            _ = manage.items
            _ = model.isPanelInLibrary
        } onChange: { isWindowTold = true }
        withObservationTracking { _ = manage.panelOrigin } onChange: { isOriginTold = true }

        model.keepColumns(pane: 420)
        manage.keep(panelOrigin: CGPoint(x: 900, y: -14))

        XCTAssertFalse(isOriginTold)
        manage.keep(panelOrigin: CGPoint(x: 897, y: -14))

        XCTAssertTrue(isOriginTold)
        XCTAssertFalse(isWindowTold)
        XCTAssertEqual(manage.columns.pane, 420)
    }

    func testThePaneTakesTheWidthOfThePanelOfTheChosenColumnsAndItsMargins() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()
        model.keepColumns(pane: 700)
        nonisolated(unsafe) var isPaneTold = false
        withObservationTracking { _ = model.manage.paneWidth } onChange: { isPaneTold = true }

        model.set(columns: 8)

        XCTAssertTrue(isPaneTold)
        XCTAssertEqual(model.manage.paneWidth, SpotTokens.panelWidth + 2 * SpotTokens.manageMargin, accuracy: 0.5)
        XCTAssertEqual(model.manage.columns.pane, model.manage.paneWidth, accuracy: 0.5)
        let wide = model.manage.paneWidth

        model.set(columns: 4)

        XCTAssertLessThan(model.manage.paneWidth, wide)
        XCTAssertEqual(model.manage.paneWidth, SpotTokens.libraryPaneWidth, accuracy: 0.5)
    }
}
