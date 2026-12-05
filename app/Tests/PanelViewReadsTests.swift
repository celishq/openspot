import XCTest
@testable import OpenspotCore

@MainActor
final class PanelViewReadsTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!
    private var suite = ""
    private var host: FakeHost!
    private var model: SpotsModel!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-reads-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
        suite = "openspot-reads-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let host = FakeHost()
        self.host = host
        let files = AppPlaces(
            environment: ["OPENSPOT_SPOTS": spots.path, "OPENSPOT_CONFIG": folder.appendingPathComponent("config").path],
            home: folder,
            defaults: defaults
        )
        model = SpotsModel(host: host, files: files, runs: SpotRuns(stopPause: 0.2, prepare: { await host.prepare($0, glyphs: $1) }))
        host.model = model
    }

    override func tearDown() async throws {
        model.quit()
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: folder)
    }

    private var spots: URL {
        folder.appendingPathComponent("spots", isDirectory: true)
    }

    private func openList() async throws {
        try TestSpot(toml: "", body: "printf 'item=a\\ntitle=Apple\\n\\nitem=b\\ntitle=Banana\\n'").write(to: spots.spotFile("list"))
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.transition.phase == .open && model.openSheetID == "list" && model.openItems?.shown.count == 2 }
    }

    func testAScrollOfThePanelTellsNoReaderOfTheSheetsCardWhileNoSheetShows() async throws {
        model.panelScrolled(to: 10)
        nonisolated(unsafe) var changed = false
        withObservationTracking { _ = model.cardScroll } onChange: { changed = true }

        model.panelScrolled(to: 40)

        XCTAssertFalse(changed)
        XCTAssertEqual(model.panelScroll, 40)
    }

    func testASheetGrowsFromWhereItsCardWasScrolledToAndAScrollWhileItShowsTellsNoReader() async throws {
        model.panelScrolled(to: 40)

        try await openList()

        XCTAssertEqual(model.cardScroll, 40)
        nonisolated(unsafe) var changed = false
        withObservationTracking { _ = model.cardScroll } onChange: { changed = true }
        model.panelScrolled(to: 60)
        XCTAssertFalse(changed)
    }

    func testASheetClosesToWhereItsCardIsScrolledToNow() async throws {
        try await openList()
        model.panelScrolled(to: 60)

        model.transition.hide(moves: true)

        XCTAssertEqual(model.transition.phase, .closing)
        XCTAssertEqual(model.cardScroll, 60)
    }

    private func showTwoCards() async throws -> (list: Int, other: Int) {
        try TestSpot(toml: "", body: "printf 'item=a\\ntitle=Apple\\n\\nitem=b\\ntitle=Banana\\n'").write(to: spots.spotFile("list"))
        try TestSpot(toml: "", body: "true").write(to: spots.spotFile("other"))
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        let list = try XCTUnwrap(model.visible.firstIndex { $0.id == "list" })
        let other = try XCTUnwrap(model.visible.firstIndex { $0.id == "other" })
        model.selected = list
        return (list, other)
    }

    func testASheetThatOpensAndClosesTellsNoReaderOfTheFocusOfAnotherCard() async throws {
        let cards = try await showTwoCards()
        nonisolated(unsafe) var changed = false
        withObservationTracking { _ = model.focus(ofCard: cards.other) } onChange: { changed = true }

        model.press("list")
        try await wait("the open list") { model.transition.phase == .open && model.openSheetID == "list" }
        model.closeSheet(moving: false)

        XCTAssertFalse(changed)
    }

    func testASheetThatOpensTellsTheReaderOfTheMenusCard() async throws {
        _ = try await showTwoCards()
        nonisolated(unsafe) var changed = false
        withObservationTracking { _ = model.menuCard } onChange: { changed = true }

        model.press("list")
        try await wait("the open list") { model.transition.phase == .open && model.openSheetID == "list" }

        XCTAssertTrue(changed)
    }
    private func grown(_ placement: SpotPlacement, scroll: CGFloat) -> CGRect {
        let origin = SpotTokens.panelOrigin(scrollOffset: scroll)
        let card = placement.rect.offsetBy(dx: origin.x, dy: origin.y)
        let width = SpotTokens.width(columns: placement.size.columns) * MotionTokens.focusedScale
        let height = SpotTokens.height(rows: placement.size.rows) * MotionTokens.focusedScale
        return CGRect(x: card.midX - width / 2, y: card.midY - height / 2, width: width, height: height)
    }

    func testTheActionsMenuOfThePanelTakesTheSelectedCardsGrownRestAndNoCardWhileASheetShows() async throws {
        let cards = try await showTwoCards()
        let placement = try XCTUnwrap(model.placements.first { $0.index == cards.list })

        XCTAssertEqual(model.menuCard, grown(placement, scroll: 0))

        model.press("list")
        try await wait("the open list") { model.transition.phase == .open && model.openSheetID == "list" }
        XCTAssertNil(model.menuCard)
    }
    func testAScrollTellsTheReaderOfTheMenusCardFrameOnlyWhileTheMenuShows() async throws {
        try TestSpot(toml: "title = 'Weather'\n[actions.hot]\ntitle = 'Hot'\n[on]\n\"openspot.sheet.open\" = true", body: ":").write(to: spots.spotFile("weather"))
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: "weather") }
        try await model.reloadOnPanel()
        model.isShown = true
        let index = try XCTUnwrap(model.visible.firstIndex { $0.id == "weather" })
        model.selected = index
        let placement = try XCTUnwrap(model.placements.first { $0.index == index })
        nonisolated(unsafe) var changed = false
        withObservationTracking { _ = model.menuCard } onChange: { changed = true }
        model.panelScrolled(to: 10)
        XCTAssertFalse(changed)

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        XCTAssertTrue(model.isMenuOpen)
        changed = false
        withObservationTracking { _ = model.menuCard } onChange: { changed = true }
        model.panelScrolled(to: 40)

        XCTAssertTrue(changed)
        XCTAssertEqual(model.menuCard, grown(placement, scroll: 40))
    }
}
