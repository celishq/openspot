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

    func testThePaneFitsThePanelOfTheChosenColumnsAndTheWindowIsTheSumOfTheLeastOfEachColumn() {
        for (columns, pane, window) in [(4, 337.0, 986.0), (6, 487.0, 1136.0), (8, 637.0, 1286.0)] {
            let panes = LibraryColumns.paneWidths(columns: columns)
            let windows = LibraryColumns.windowWidths(columns: columns)

            XCTAssertEqual(panes.lowerBound, pane, accuracy: 0.5, "\(columns)")
            XCTAssertEqual(panes.lowerBound, SpotTokens.width(columns: columns) + 2 * SpotTokens.libraryMargin, accuracy: 0.5, "\(columns)")
            XCTAssertEqual(panes.upperBound, panes.lowerBound + SpotTokens.libraryPaneRoom, accuracy: 0.5, "\(columns)")
            XCTAssertEqual(windows.lowerBound, window, accuracy: 0.5, "\(columns)")
            XCTAssertEqual(windows.lowerBound, panes.lowerBound + SpotTokens.libraryContentMin + SpotTokens.libraryInspector, accuracy: 0.5, "\(columns)")
            XCTAssertEqual(windows.upperBound, panes.upperBound + SpotTokens.libraryContentMax + SpotTokens.libraryInspectorMax, accuracy: 0.5, "\(columns)")
        }
    }

    func testAWindowTooNarrowForTheChosenColumnsGrowsToTheirLeastAndAWideOneStays() {
        XCTAssertEqual(LibraryColumns.fit(window: 1000, columns: 8), 1286, accuracy: 0.5)
        XCTAssertEqual(LibraryColumns.fit(window: 1400, columns: 8), 1400)
        XCTAssertEqual(LibraryColumns.fit(window: 1400, columns: 4), 1400)
        XCTAssertEqual(LibraryColumns.fit(window: 9000, columns: 4), LibraryColumns.windowWidths(columns: 4).upperBound)
    }

    func testTheListAndTheDetailsKeepTheirOwnLeastWidthsWhateverTheColumns() {
        XCTAssertEqual(SpotTokens.libraryContentMin, 300, accuracy: 0.5)
        XCTAssertEqual(SpotTokens.libraryInspector, SpotTokens.width(columns: 4) + 2 * (SpotTokens.pageFormInset + SpotTokens.pageTileBleed), accuracy: 0.5)
        XCTAssertGreaterThan(SpotTokens.libraryContentMax, SpotTokens.libraryContentMin)
        XCTAssertGreaterThan(SpotTokens.libraryInspectorMax, SpotTokens.libraryContentMax)
        XCTAssertEqual(LibraryColumns().list(in: 4000), SpotTokens.libraryContentMax)
    }

    func testTheNarrowestDetailsHoldTheWidestCardAtItsRealSize() {
        let widest = SpotSize.all.map(\.columns).max() ?? 0
        XCTAssertGreaterThanOrEqual(SpotTokens.libraryInspector, SpotTokens.width(columns: widest) + 2 * (SpotTokens.pageFormInset + SpotTokens.pageTileBleed))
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

    func testAMeasureOfTheCopyTellsOnlyTheReaderOfThePanelOriginAndOnlyWhenItMoves() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()
        let library = model.library
        model.keepLibrary(window: CGRect(x: 0, y: 0, width: 1400, height: 900))
        model.keepLibraryPanel(at: CGPoint(x: 900, y: 40))
        nonisolated(unsafe) var isWindowTold = false
        nonisolated(unsafe) var isOriginTold = false
        withObservationTracking {
            _ = library.isPaneShown
            _ = library.items
            _ = model.libraryDock
        } onChange: { isWindowTold = true }
        withObservationTracking { _ = library.panelOrigin } onChange: { isOriginTold = true }

        model.keepColumns(pane: 426)
        model.keepLibraryPanel(at: CGPoint(x: 900, y: 40))

        XCTAssertFalse(isOriginTold)
        model.keepLibraryPanel(at: CGPoint(x: 894, y: 40))

        XCTAssertTrue(isOriginTold)
        XCTAssertFalse(isWindowTold)
        XCTAssertEqual(library.panelOrigin, CGPoint(x: 894, y: 40))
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
        XCTAssertEqual(model.library.paneWidth, LibraryColumns.paneWidths(columns: 4).lowerBound, accuracy: 0.5)
    }
}
