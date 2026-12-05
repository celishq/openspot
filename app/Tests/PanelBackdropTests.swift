import XCTest
@testable import OpenspotCore

@MainActor
final class PanelBackdropTests: PanelCase {
    private let edges = 2 * SpotTokens.halo + SpotTokens.hintBlock

    func testTheBackdropOfAnEmptyPanelHoldsTheFieldAndTheHint() async throws {
        await model.reload()

        XCTAssertEqual(model.backdrop, CGRect(x: 0, y: 0, width: SpotTokens.windowWidth, height: edges + SpotTokens.cell))
    }

    func testTheBackdropOfThePanelEndsUnderItsLastCard() async throws {
        try script("list", toml: "title = 'List'", "printf 'item=a\\ntitle=A\\n'")
        await model.reload()

        let cards = SpotPlacement.height(of: model.placements)
        XCTAssertGreaterThan(cards, 0)
        XCTAssertEqual(model.backdrop, CGRect(x: 0, y: 0, width: SpotTokens.windowWidth, height: edges + SpotTokens.cell + SpotTokens.rowGap + cards))
    }

    func testTheBackdropOfAnOpenSheetHasTheHeightOfTheSheetAndGoesBackToThePanelWhenItCloses() async throws {
        try await openList()
        let panel = model.panelHeight

        XCTAssertEqual(model.backdrop.height, SpotTokens.sheetRect(rows: 1).height + edges)
        XCTAssertNotEqual(model.backdrop.height, panel)

        XCTAssertTrue(model.handleKey(escape))
        try await wait("the closed sheet") { self.model.transition.id == nil }

        XCTAssertEqual(model.backdrop.height, panel)
    }

    func testTheBackdropOfAnOpenSheetHoldsTheRoomOfAStepUntilTheStepEnds() async throws {
        try await openList()
        let sheet = try XCTUnwrap(model.openSheet?.sheetRect)
        let from = sheet.insetBy(dx: 0, dy: -20)
        model.flowEdges = model.flowEdges.standing(at: from, holding: nil, in: model.flow, title: { _ in "" })
        XCTAssertEqual(model.flowEdges.heldHeight(of: sheet), 40)

        XCTAssertEqual(model.backdrop.height, sheet.height + edges + 40)
    }

    func testTheBackdropUnderTheMenuReachesTheEndOfTheMenu() async throws {
        try script("weather", toml: "title = 'Weather'\n[actions.hot]\ntitle = 'Hot'\n[actions.cold]\ntitle = 'Cold'\n[on]\n\"openspot.sheet.open\" = true", ":")
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: "weather") }
        await model.reload()
        model.isShown = true
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "weather" })
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let frame = ActionMenuFrame(item: CGRect(x: 16, y: 80, width: 80, height: 80), menu: try XCTUnwrap(model.menu), bounds: ActionMenuFrame.bounds(under: SpotTokens.panelTop))
        model.placeMenu(frame)
        try await wait("the grow") { self.model.menuSession?.phase != .opening }

        XCTAssertEqual(model.backdrop.height, max(frame.rect.maxY + SpotTokens.halo + SpotTokens.hintBlock, model.panelHeight))

        model.closeMenu()
        try await wait("the closed menu") { self.model.menuSession == nil }

        XCTAssertEqual(model.backdrop.height, model.panelHeight)
    }

    func testATypedKeyThatLeavesTheBackdropAsItIsTellsNoReaderOfIt() async throws {
        try script("list", toml: "title = 'List'", "printf 'item=a\\ntitle=A\\n'")
        await model.reload()
        model.query = "l"
        let rect = model.backdrop
        nonisolated(unsafe) var told = false
        withObservationTracking { _ = model.backdrop } onChange: { told = true }

        model.query = "li"

        XCTAssertEqual(model.backdrop, rect)
        XCTAssertFalse(told)
    }

    func testTheBackdropAndTheSearchSpanTheChosenColumns() async throws {
        try script("list", toml: "title = 'List'", "printf 'item=a\\ntitle=A\\n'")
        await model.reload()
        let four = SpotTokens.windowWidth
        model.panel = PanelLayout(columns: 8)
        defer { model.panel = PanelLayout() }

        XCTAssertEqual(SpotTokens.windowWidth, four + 4 * (SpotTokens.cell + SpotTokens.columnGap))
        XCTAssertEqual(model.backdrop, CGRect(x: 0, y: 0, width: SpotTokens.windowWidth, height: model.panelHeight))

        model.query = "list"

        XCTAssertEqual(model.backdrop.width, SpotTokens.windowWidth)
        XCTAssertEqual(model.placements.first?.size, SpotSize(columns: 8, rows: 1))
    }
}
