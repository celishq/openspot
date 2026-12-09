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

    func testEachColumnHasAMostWidthAndTheDetailsStayTheWidest() {
        XCTAssertGreaterThan(SpotTokens.libraryContentMax, SpotTokens.libraryContentMin)
        XCTAssertGreaterThan(SpotTokens.libraryPaneMax, SpotTokens.libraryPaneWidth)
        XCTAssertGreaterThan(SpotTokens.libraryInspectorMax, SpotTokens.libraryContentMax)
        XCTAssertGreaterThan(SpotTokens.libraryInspectorMax, SpotTokens.libraryPaneMax)
        XCTAssertEqual(SpotTokens.libraryWindowMaxWidth, SpotTokens.libraryContentMax + SpotTokens.libraryInspectorMax + SpotTokens.libraryPaneMax)
        XCTAssertEqual(LibraryColumns().list(in: 4000), SpotTokens.libraryContentMax)
    }

    func testTheWindowKeepsTheLeastRoomOfEachColumn() {
        XCTAssertEqual(SpotTokens.libraryWindowMinSize.width, SpotTokens.libraryPaneWidth + SpotTokens.libraryContentMin + SpotTokens.libraryInspector)
    }

    func testTheNarrowestDetailsHoldTheWidestCardAtItsRealSize() {
        XCTAssertGreaterThanOrEqual(SpotTokens.libraryInspector, SpotTokens.panelWidth + 2 * (SpotTokens.pageFormInset + SpotTokens.pageTileBleed))
    }

    func testThePanelSitsInThePaneAtTheRightEdgeUnderTheToolbar() {
        let columns = LibraryColumns()
        let origin = columns.panelOrigin(in: 1600, top: 52)

        XCTAssertEqual(origin.x + SpotTokens.halo, 1600 - columns.pane + (columns.pane - SpotTokens.panelWidth) / 2, accuracy: 0.5)
        XCTAssertEqual(origin.y + SpotTokens.halo, 52 + SpotTokens.libraryMargin, accuracy: 0.5)
    }

    func testTheColumnWidthsAndTheHiddenPaneLastFromOneLibraryToTheNext() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()

        XCTAssertTrue(model.library.isPaneShown)
        model.keepColumns(list: 410, pane: 380)
        model.togglePane()
        XCTAssertFalse(model.library.isPaneShown)
        model.endArranging(moving: false)
        relaunch()
        await model.reload()
        model.arrange()

        XCTAssertEqual(model.library.columns, LibraryColumns(list: 410, pane: 380, isPaneShown: false))
        XCTAssertFalse(model.library.isPaneShown)
    }

    func testThePanelHoldsFocusWhileTheLibraryOpensWithItsPaneHidden() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()
        model.togglePane()
        model.endArranging()

        model.arrange()

        XCTAssertFalse(model.library.isPaneShown)
        XCTAssertEqual(host.heldDuringArranges, [true, true])
    }

    func testClosingThePaneThenTheWindowOpensTheLibraryWithThePaneClosedAtTheWidthItHadBeforeItFolded() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()
        model.keepColumns(list: 410, pane: 380)
        host.heldEnds = []

        model.togglePane()
        model.keepColumns(pane: 120)
        let ends = host.heldEnds ?? []
        host.heldEnds = nil
        ends.forEach { $0() }
        model.keepColumns(pane: 40)
        model.endArranging(moving: false)
        model.arrange()

        XCTAssertFalse(model.library.isPaneShown)
        XCTAssertEqual(model.library.columns, LibraryColumns(list: 410, pane: 380, isPaneShown: false))
        XCTAssertEqual(model.library.paneWidth, 380)
    }

    func testClosingTheWindowWhileThePaneMovesOpensTheLibraryWithThePaneWhereThePressLeftIt() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()
        model.keepColumns(list: 410, pane: 380)
        model.togglePane()
        host.heldEnds = []

        model.togglePane()
        model.keepColumns(pane: 90)
        model.endArranging(moving: false)
        let late = host.heldEnds ?? []
        host.heldEnds = nil
        model.arrange()
        late.forEach { $0() }

        XCTAssertTrue(model.library.isPaneShown)
        XCTAssertEqual(model.library.columns, LibraryColumns(list: 410, pane: 380, isPaneShown: true))
        XCTAssertEqual(model.library.paneWidth, 380)
        model.keepColumns(pane: 400)
        XCTAssertEqual(model.library.columns.pane, 400)
    }

    func testAStepOfThePaneDividerTellsOnlyTheReaderOfThePanelOriginAndOnlyWhenItMoves() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()
        let library = model.library
        model.keepLibrary(window: CGRect(x: 0, y: 0, width: 1400, height: 900), top: 52)
        model.keepColumns(pane: 420)
        nonisolated(unsafe) var isWindowTold = false
        nonisolated(unsafe) var isOriginTold = false
        withObservationTracking {
            _ = library.isPaneShown
            _ = library.items
            _ = model.libraryDock
        } onChange: { isWindowTold = true }
        withObservationTracking { _ = library.panelOrigin } onChange: { isOriginTold = true }

        model.keepColumns(pane: 420)

        XCTAssertFalse(isOriginTold)
        model.keepColumns(pane: 426)

        XCTAssertTrue(isOriginTold)
        XCTAssertFalse(isWindowTold)
        XCTAssertEqual(library.panelOrigin, library.columns.panelOrigin(in: 1400, top: 52))
    }

    func testThePaneTakesTheWidthOfThePanelOfTheChosenColumnsAndItsMargins() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()
        model.keepColumns(pane: 700)
        nonisolated(unsafe) var isPaneTold = false
        withObservationTracking { _ = model.library.paneWidth } onChange: { isPaneTold = true }

        model.set(columns: 8)

        XCTAssertTrue(isPaneTold)
        XCTAssertEqual(model.library.paneWidth, SpotTokens.panelWidth + 2 * SpotTokens.libraryMargin, accuracy: 0.5)
        XCTAssertEqual(model.library.columns.pane, model.library.paneWidth, accuracy: 0.5)
        let wide = model.library.paneWidth

        model.set(columns: 4)

        XCTAssertLessThan(model.library.paneWidth, wide)
        XCTAssertEqual(model.library.paneWidth, SpotTokens.libraryPaneWidth, accuracy: 0.5)
    }
}
