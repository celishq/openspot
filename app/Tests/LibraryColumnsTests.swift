import XCTest
@testable import OpenspotCore

@MainActor
final class LibraryColumnsTests: PanelCase {
    func testTheDetailsTakeTwoFifthsOfTheWindowAndTheListTheRest() {
        let columns = LibraryColumns()

        XCTAssertEqual(columns.details(in: 1600), 640, accuracy: 0.5)
        XCTAssertEqual(columns.list(in: 1600), 1600 - 640 - columns.pane, accuracy: 0.5)
        XCTAssertGreaterThan(columns.details(in: 1600), columns.list(in: 1600))
    }

    func testThePaneAndTheWindowKeepTheirWidthsWhateverTheColumns() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()
        var widths: [Int: (ClosedRange<CGFloat>, ClosedRange<CGFloat>)] = [:]

        for columns in [4, 8] {
            model.set(columns: columns)
            widths[columns] = (LibraryColumns.paneWidths, LibraryColumns.windowWidths)
        }

        XCTAssertEqual(widths[4]?.0, widths[8]?.0)
        XCTAssertEqual(widths[4]?.1, widths[8]?.1)
        XCTAssertEqual(widths[8]?.0.lowerBound ?? 0, 337, accuracy: 0.5)
        XCTAssertEqual(widths[8]?.1.lowerBound ?? 0, 994, accuracy: 0.5)
    }

    func testTheListAndTheDetailsKeepTheirOwnLeastWidthsWhateverTheColumns() {
        XCTAssertEqual(SpotTokens.libraryContentMin, 300, accuracy: 0.5)
        XCTAssertEqual(SpotTokens.libraryDetails, SpotTokens.width(columns: 4) + 2 * (SpotTokens.pageFormInset + SpotTokens.pageTileBleed), accuracy: 0.5)
        XCTAssertGreaterThan(SpotTokens.libraryContentMax, SpotTokens.libraryContentMin)
        XCTAssertGreaterThan(SpotTokens.libraryDetailsMax, SpotTokens.libraryContentMax)
        XCTAssertEqual(LibraryColumns().list(in: 4000), SpotTokens.libraryContentMax)
    }

    func testWidthsThatFitTheWindowStayAsTheyAre() {
        let columns = LibraryColumns(list: 400, pane: 380)

        XCTAssertEqual(columns.fitted(in: 1286), columns)
    }

    func testAListAndAPaneTooWideForTheWindowGiveBackRoomListFirstSoTheDetailsKeepTheirLeastWidth() {
        let tight = LibraryColumns(list: 500, pane: 457).fitted(in: 1000)

        XCTAssertEqual(tight.list(in: 1000), SpotTokens.libraryContentMin, accuracy: 0.5)
        XCTAssertEqual(Self.details(of: tight, in: 1000), SpotTokens.libraryDetails, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(tight.pane, LibraryColumns.paneWidths.lowerBound)
    }

    func testTheListIsNeverWiderThanTheDetails() {
        let wide = LibraryColumns(list: 500, pane: 457).fitted(in: 1294)
        let hidden = LibraryColumns(list: 700, pane: 457, isPaneShown: false).fitted(in: 1000)

        XCTAssertEqual(wide.pane, 457)
        XCTAssertEqual(wide.list(in: 1294) + SpotTokens.librarySidebarInset, Self.details(of: wide, in: 1294), accuracy: 0.5)
        XCTAssertEqual(hidden.pane, 457)
        XCTAssertEqual(hidden.list(in: 1000) + SpotTokens.librarySidebarInset, Self.details(of: hidden, in: 1000), accuracy: 0.5)
    }

    func testTheListLeavesRoomForThePaneToGrowToItsWidest() {
        let width = SpotTokens.libraryWindowSize.width
        let opened = LibraryColumns().fitted(in: width)
        let widest = LibraryColumns(list: opened.list(in: width), pane: LibraryColumns.paneWidths.upperBound)

        XCTAssertLessThanOrEqual(widest.list(in: width) + SpotTokens.librarySidebarInset, Self.details(of: widest, in: width) + 0.5)
    }

    private static func details(of columns: LibraryColumns, in width: CGFloat) -> CGFloat {
        width - columns.list(in: width) - SpotTokens.librarySidebarInset - (columns.isPaneShown ? columns.pane : 0)
    }

    func testTheNarrowestDetailsHoldTheWidestCardAtItsRealSize() {
        let widest = SpotSize.all.map(\.columns).max() ?? 0
        XCTAssertGreaterThanOrEqual(SpotTokens.libraryDetails, SpotTokens.width(columns: widest) + 2 * (SpotTokens.pageFormInset + SpotTokens.pageTileBleed))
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

    func testTheCornerOfThePanelMeasuredWhileThePaneMovesTellsNoReaderUntilTheMoveEnds() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()
        model.keepLibraryPanel(corner: CGPoint(x: 600, y: 80))
        host.heldEnds = []
        model.togglePane()
        nonisolated(unsafe) var isTold = false
        withObservationTracking { _ = model.library.panelOrigin } onChange: { isTold = true }

        model.keepLibraryPanel(corner: CGPoint(x: 700, y: 80))
        model.keepLibraryPanel(corner: CGPoint(x: 800, y: 80))

        XCTAssertFalse(isTold)
        let ends = host.heldEnds ?? []
        host.heldEnds = nil
        ends.forEach { $0() }
        XCTAssertTrue(isTold)
        XCTAssertEqual(model.library.panelOrigin.x, 800 - SpotTokens.halo * model.library.scale, accuracy: 0.001)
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
        model.keepLibraryPanel(corner: CGPoint(x: 990, y: 130))
        nonisolated(unsafe) var isWindowTold = false
        nonisolated(unsafe) var isOriginTold = false
        withObservationTracking {
            _ = library.isPaneShown
            _ = library.items
            _ = model.libraryDock
        } onChange: { isWindowTold = true }
        withObservationTracking { _ = library.panelOrigin } onChange: { isOriginTold = true }

        model.keepColumns(pane: 426)
        model.keepLibraryPanel(corner: CGPoint(x: 990, y: 130))

        XCTAssertFalse(isOriginTold)
        model.keepLibraryPanel(corner: CGPoint(x: 984, y: 130))

        XCTAssertTrue(isOriginTold)
        XCTAssertFalse(isWindowTold)
        XCTAssertEqual(library.panelOrigin, CGPoint(x: 894, y: 40))
    }

    func testAChangeOfColumnsKeepsThePaneWidth() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()
        model.keepColumns(pane: 400)
        let width = model.library.paneWidth

        model.set(columns: 8)

        XCTAssertEqual(model.library.paneWidth, width)
        XCTAssertEqual(model.library.columns.pane, 400)
    }
}
