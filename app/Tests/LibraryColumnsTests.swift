import XCTest
@testable import OpenspotCore

@MainActor
final class LibraryColumnsTests: PanelCase {
    func testTheListOpensAtItsWidestInAWideWindow() {
        XCTAssertEqual(LibraryColumns().split(in: 4000).list, LibraryColumns.listWidths.upperBound)
    }

    func testTheColumnsFillTheWindowWithTheSidebarInset() {
        for (columns, width) in [(LibraryColumns(), 1294.0), (LibraryColumns(list: 500, pane: 457), 1000), (LibraryColumns(list: 700, isPaneShown: false), 1000)] {
            let split = columns.split(in: width)

            XCTAssertEqual(split.list + SpotTokens.librarySidebarInset + split.details + (columns.isPaneShown ? split.pane : 0), width, accuracy: 0.5)
        }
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
        XCTAssertEqual(widths[8]?.0.lowerBound ?? 0, 309, accuracy: 0.5)
        XCTAssertEqual(widths[8]?.1.lowerBound ?? 0, 966, accuracy: 0.5)
    }

    func testTheListAndTheDetailsKeepTheirOwnLeastWidthsWhateverTheColumns() {
        XCTAssertEqual(LibraryColumns.listWidths.lowerBound, 300, accuracy: 0.5)
        XCTAssertEqual(LibraryColumns.detailsWidths.lowerBound, SpotTokens.width(columns: 4) + 2 * (SpotTokens.pageFormInset + SpotTokens.pageTileBleed), accuracy: 0.5)
        XCTAssertGreaterThan(LibraryColumns.detailsWidths.upperBound, LibraryColumns.listWidths.upperBound)
    }

    func testWidthsThatFitTheWindowStayAsTheyAre() {
        let split = LibraryColumns(list: 400, pane: 380).split(in: 1286)

        XCTAssertEqual(split.list, 400)
        XCTAssertEqual(split.pane, 380)
    }

    func testAListAndAPaneTooWideForTheWindowGiveBackRoomListFirstSoTheDetailsKeepTheirLeastWidth() {
        let tight = LibraryColumns(list: 500, pane: 457).split(in: 1000)

        XCTAssertEqual(tight.list, LibraryColumns.listWidths.lowerBound, accuracy: 0.5)
        XCTAssertEqual(tight.details, LibraryColumns.detailsWidths.lowerBound, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(tight.pane, LibraryColumns.paneWidths.lowerBound)
    }

    func testTheSidebarIsNeverWiderThanTheDetailsSinceMacOS26KeepsTheDetailsAtLeastAsWide() {
        let widest = LibraryColumns.paneWidths.upperBound
        let wide = LibraryColumns(list: 500, pane: widest).split(in: 1294)
        let hidden = LibraryColumns(list: 700, pane: widest, isPaneShown: false).split(in: 1000)

        XCTAssertEqual(wide.pane, widest)
        XCTAssertEqual(wide.list + SpotTokens.librarySidebarInset, wide.details, accuracy: 0.5)
        XCTAssertEqual(hidden.pane, widest)
        XCTAssertEqual(hidden.list + SpotTokens.librarySidebarInset, hidden.details, accuracy: 0.5)
    }

    func testTheListLeavesRoomForThePaneToGrowToItsWidest() {
        let width = SpotTokens.libraryWindowSize.width
        let opened = LibraryColumns().split(in: width)
        let widest = LibraryColumns(list: opened.list, pane: LibraryColumns.paneWidths.upperBound).split(in: width)

        XCTAssertLessThanOrEqual(widest.list + SpotTokens.librarySidebarInset, widest.details + 0.5)
    }

    func testTheSplitTakesTheListAtItsLastMeasure() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.arrange()

        model.keepColumns(list: 320)

        XCTAssertEqual(model.library.split.list, 320)
    }

    func testTheNarrowestDetailsHoldTheWidestCardAtItsRealSize() {
        let widest = SpotSize.all.map(\.columns).max() ?? 0
        XCTAssertGreaterThanOrEqual(LibraryColumns.detailsWidths.lowerBound, SpotTokens.width(columns: widest) + 2 * (SpotTokens.pageFormInset + SpotTokens.pageTileBleed))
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

        XCTAssertEqual(model.library.keptColumns, LibraryColumns(list: 410, pane: 380, isPaneShown: false))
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
        XCTAssertEqual(model.library.keptColumns, LibraryColumns(list: 410, pane: 380, isPaneShown: false))
        XCTAssertEqual(model.library.shownColumns.pane, 380)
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
        XCTAssertEqual(model.library.keptColumns, LibraryColumns(list: 410, pane: 380, isPaneShown: true))
        XCTAssertEqual(model.library.shownColumns.pane, 380)
        model.keepColumns(pane: 400)
        XCTAssertEqual(model.library.keptColumns.pane, 400)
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
        let width = model.library.shownColumns.pane

        model.set(columns: 8)

        XCTAssertEqual(model.library.shownColumns.pane, width)
        XCTAssertEqual(model.library.keptColumns.pane, 400)
    }
}
