import XCTest
@testable import OpenspotCore

@MainActor
final class HubColumnsTests: PanelCase {
    func testTheListOpensAtItsWidestInAWideWindow() {
        XCTAssertEqual(HubColumns().split(in: 4000).list, HubColumns.listWidths.upperBound)
    }

    func testTheColumnsFillTheWindowWithTheSidebarInset() {
        for (columns, width) in [(HubColumns(), 1294.0), (HubColumns(list: 500, pane: 457), 1000), (HubColumns(list: 700, isPaneShown: false), 1000)] {
            let split = columns.split(in: width)

            XCTAssertEqual(split.list + SpotTokens.hubSidebarInset + split.details + (columns.isPaneShown ? split.pane : 0), width, accuracy: 0.5)
        }
    }

    func testThePaneAndTheWindowKeepTheirWidthsWhateverTheColumns() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.openHub()
        var widths: [Int: (ClosedRange<CGFloat>, ClosedRange<CGFloat>)] = [:]

        for columns in [4, 8] {
            model.set(columns: columns)
            widths[columns] = (HubColumns.paneWidths, HubColumns.windowWidths)
        }

        XCTAssertEqual(widths[4]?.0, widths[8]?.0)
        XCTAssertEqual(widths[4]?.1, widths[8]?.1)
        XCTAssertEqual(widths[8]?.0.lowerBound ?? 0, 309, accuracy: 0.5)
        XCTAssertEqual(widths[8]?.1.lowerBound ?? 0, 946, accuracy: 0.5)
    }

    func testTheListAndTheDetailsKeepTheirOwnLeastWidthsWhateverTheColumns() {
        XCTAssertEqual(HubColumns.listWidths.lowerBound, 280, accuracy: 0.5)
        XCTAssertEqual(HubColumns.detailsWidths.lowerBound, SpotTokens.width(columns: 4) + 2 * (SpotTokens.pageFormInset + SpotTokens.pageTileBleed), accuracy: 0.5)
        XCTAssertGreaterThan(HubColumns.detailsWidths.upperBound, HubColumns.listWidths.upperBound)
    }

    func testWidthsThatFitTheWindowStayAsTheyAre() {
        let split = HubColumns(list: 400, pane: 380).split(in: 1286)

        XCTAssertEqual(split.list, 400)
        XCTAssertEqual(split.pane, 380)
    }

    func testAListAndAPaneTooWideForTheWindowGiveBackRoomListFirstSoTheDetailsKeepTheirLeastWidth() {
        let tight = HubColumns(list: 500, pane: 457).split(in: 1000)

        XCTAssertEqual(tight.list, HubColumns.listWidths.lowerBound, accuracy: 0.5)
        XCTAssertEqual(tight.details, HubColumns.detailsWidths.lowerBound, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(tight.pane, HubColumns.paneWidths.lowerBound)
    }

    func testTheSidebarIsNeverWiderThanTheDetailsSinceMacOS26KeepsTheDetailsAtLeastAsWide() {
        let widest = HubColumns.paneWidths.upperBound
        let wide = HubColumns(list: 500, pane: widest).split(in: 1294)
        let hidden = HubColumns(list: 700, pane: widest, isPaneShown: false).split(in: 1000)

        XCTAssertEqual(wide.pane, widest)
        XCTAssertEqual(wide.list + SpotTokens.hubSidebarInset, wide.details, accuracy: 0.5)
        XCTAssertEqual(hidden.pane, widest)
        XCTAssertEqual(hidden.list + SpotTokens.hubSidebarInset, hidden.details, accuracy: 0.5)
    }

    func testTheListLeavesRoomForThePaneToGrowToItsWidest() {
        let width = SpotTokens.hubWindowSize.width
        let opened = HubColumns().split(in: width)
        let widest = HubColumns(list: opened.list, pane: HubColumns.paneWidths.upperBound).split(in: width)

        XCTAssertLessThanOrEqual(widest.list + SpotTokens.hubSidebarInset, widest.details + 0.5)
    }

    func testTheSplitTakesTheListAtItsLastMeasure() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.openHub()

        model.keepColumns(list: 320)

        XCTAssertEqual(model.hub.pane.split.list, 320)
    }

    func testTheNarrowestDetailsHoldTheWidestCardAtItsRealSize() {
        let widest = SpotSize.all.map(\.columns).max() ?? 0
        XCTAssertGreaterThanOrEqual(HubColumns.detailsWidths.lowerBound, SpotTokens.width(columns: widest) + 2 * (SpotTokens.pageFormInset + SpotTokens.pageTileBleed))
    }

    func testTheColumnWidthsAndTheHiddenPaneLastFromOneHubToTheNext() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.openHub()

        XCTAssertTrue(model.hub.pane.isShown)
        model.keepColumns(list: 410, pane: 380)
        model.togglePane()
        XCTAssertFalse(model.hub.pane.isShown)
        model.closeHub(givesPanel: true)
        relaunch()
        await model.reload()
        model.openHub()

        XCTAssertEqual(model.hub.pane.keptColumns, HubColumns(list: 410, pane: 380, isPaneShown: false))
        XCTAssertFalse(model.hub.pane.isShown)
    }

    func testThePanelHoldsFocusWhileTheHubOpensWithItsPaneHidden() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.openHub()
        model.togglePane()
        model.closeHub(givesPanel: true)

        model.openHub()

        XCTAssertFalse(model.hub.pane.isShown)
        XCTAssertEqual(host.heldDuringArranges, [true, true])
    }

    func testTheCornerOfThePanelMeasuredWhileThePaneMovesTellsNoReaderUntilTheMoveEnds() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.openHub()
        model.keepHubPanel(corner: CGPoint(x: 600, y: 80))
        host.heldEnds = []
        model.togglePane()
        nonisolated(unsafe) var isTold = false
        withObservationTracking { _ = model.hub.pane.panelOrigin } onChange: { isTold = true }

        model.keepHubPanel(corner: CGPoint(x: 700, y: 80))
        model.keepHubPanel(corner: CGPoint(x: 800, y: 80))

        XCTAssertFalse(isTold)
        let ends = host.heldEnds ?? []
        host.heldEnds = nil
        ends.forEach { $0() }
        XCTAssertTrue(isTold)
        XCTAssertEqual(model.hub.pane.panelOrigin.x, 800 - SpotTokens.halo * model.hub.pane.scale, accuracy: 0.001)
    }

    func testClosingThePaneThenTheWindowOpensTheHubWithThePaneClosedAtTheWidthItHadBeforeItFolded() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.openHub()
        model.keepColumns(list: 410, pane: 380)
        host.heldEnds = []

        model.togglePane()
        model.keepColumns(pane: 120)
        let ends = host.heldEnds ?? []
        host.heldEnds = nil
        ends.forEach { $0() }
        model.keepColumns(pane: 40)
        model.closeHub(givesPanel: true)
        model.openHub()

        XCTAssertFalse(model.hub.pane.isShown)
        XCTAssertEqual(model.hub.pane.keptColumns, HubColumns(list: 410, pane: 380, isPaneShown: false))
        XCTAssertEqual(model.hub.pane.shownColumns.pane, 380)
    }

    func testClosingTheWindowWhileThePaneMovesOpensTheHubWithThePaneWhereThePressLeftIt() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.openHub()
        model.keepColumns(list: 410, pane: 380)
        model.togglePane()
        host.heldEnds = []

        model.togglePane()
        model.keepColumns(pane: 90)
        model.closeHub(givesPanel: true)
        let late = host.heldEnds ?? []
        host.heldEnds = nil
        model.openHub()
        late.forEach { $0() }

        XCTAssertTrue(model.hub.pane.isShown)
        XCTAssertEqual(model.hub.pane.keptColumns, HubColumns(list: 410, pane: 380, isPaneShown: true))
        XCTAssertEqual(model.hub.pane.shownColumns.pane, 380)
        model.keepColumns(pane: 400)
        XCTAssertEqual(model.hub.pane.keptColumns.pane, 400)
    }

    func testAMeasureOfTheCopyTellsOnlyTheReaderOfThePanelOriginAndOnlyWhenItMoves() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.openHub()
        let hub = model.hub
        model.keepHub(window: CGRect(x: 0, y: 0, width: 1400, height: 900))
        model.keepHubPanel(corner: CGPoint(x: 990, y: 130))
        nonisolated(unsafe) var isWindowTold = false
        nonisolated(unsafe) var isOriginTold = false
        withObservationTracking {
            _ = hub.pane.isShown
            _ = hub.items
        } onChange: { isWindowTold = true }
        withObservationTracking { _ = hub.pane.panelOrigin } onChange: { isOriginTold = true }

        model.keepColumns(pane: 426)
        model.keepHubPanel(corner: CGPoint(x: 990, y: 130))

        XCTAssertFalse(isOriginTold)
        model.keepHubPanel(corner: CGPoint(x: 984, y: 130))

        XCTAssertTrue(isOriginTold)
        XCTAssertFalse(isWindowTold)
        XCTAssertEqual(hub.pane.panelOrigin, CGPoint(x: 894, y: 40))
    }

    func testAChangeOfColumnsKeepsThePaneWidth() async throws {
        try script("a", toml: "title = 'A'", "")
        await model.reload()
        model.openHub()
        model.keepColumns(pane: 400)
        let width = model.hub.pane.shownColumns.pane

        model.set(columns: 8)

        XCTAssertEqual(model.hub.pane.shownColumns.pane, width)
        XCTAssertEqual(model.hub.pane.keptColumns.pane, 400)
    }
}
