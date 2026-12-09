import XCTest
@testable import OpenspotCore

@MainActor
final class LibraryGridTests: PanelCase {
    private var library: LibraryBook {
        model.library
    }

    private var shop: URL {
        folder.appendingPathComponent("store", isDirectory: true)
    }

    override var environment: [String: String] {
        super.environment.merging(["OPENSPOT_STORE": shop.path]) { _, new in new }
    }

    override func setUpFolder() throws {
        try "#!/bin/sh\necho one\n".writeScript(to: shop.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\ndetail = 'Tells the time'")
        try "#!/bin/sh\necho one\n".writeScript(to: shop.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'")
    }

    private func arrange() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try script("beta", toml: "title = 'Beta'", "")
        try script("clockwork", toml: "title = 'Clockwork'\n[settings]\nhands = { type = 'text', title = 'Clock hands' }", "")
        await model.reload()
        model.arrange()
        try await wait("Discover lists the store", until: { library.store.count == 2 })
    }

    func testTheLibraryStartsInListAndKeepsItsViewAndGroupingUntilTheAppQuits() async throws {
        try await arrange()
        XCTAssertEqual(library.shownLayout, .list)

        model.show(layout: .icon)
        model.show(grouping: .location)
        model.endArranging(moving: false)
        model.arrange()

        XCTAssertEqual(library.layout, .icon)
        XCTAssertEqual(library.grouping, .location)
    }

    func testTheNarrowestListColumnHoldsTwoTilesOfTheGrid() {
        let room = SpotTokens.libraryContentMin - 2 * SpotTokens.pageMargin
        XCTAssertGreaterThanOrEqual(room, 2 * SpotTokens.libraryTileLeast + SpotTokens.libraryTileGap)
        XCTAssertLessThan(SpotTokens.libraryTileLeast, SpotTokens.libraryTile)
    }

    func testGroupByLocationListsOpenspotAboveYourSpots() async throws {
        try await arrange()

        model.show(grouping: .location)

        XCTAssertEqual(library.groups.map(\.title), ["Openspot", "Your Spots"])
        XCTAssertEqual(library.items.map(\.id), library.groups.flatMap { $0.items.map(\.id) })
    }

    func testTheLibraryIsGroupedByThePanelBelowOpenspotsOwnRows() async throws {
        try await arrange()
        model.pick("beta")
        model.setOnPanel(false, of: [try XCTUnwrap(library.picked)])

        XCTAssertEqual(library.grouping, .panel)
        XCTAssertEqual(library.groups.map(\.title), ["Openspot", "On the Panel", "Off the Panel"])
        XCTAssertTrue(library.groups[2].items.contains { $0.id == "beta" })
        XCTAssertFalse(library.groups[1].items.contains { $0.id == "beta" })
    }

    func testASpotThatLivesOnlyInTheSearchFieldIsListedInSearchAfterOffThePanelAndCannotGoOnThePanel() async throws {
        try script("sum", toml: "title = 'Sum'\nplaces = []\n[on]\nsearch = true", "")
        try await arrange()
        model.pick("beta")
        model.setOnPanel(false, of: [try XCTUnwrap(library.picked)])

        XCTAssertEqual(library.groups.map(\.title), ["Openspot", "On the Panel", "Off the Panel", "In Search"])
        XCTAssertEqual(library.groups[3].items.map(\.id), ["sum"])
        XCTAssertFalse(library.groups[2].items.contains { $0.id == "sum" })
        let sum = try XCTUnwrap(library.items.first { $0.id == "sum" })
        XCTAssertTrue(sum.isInSearch)
        XCTAssertNil(sum.panelAct)
        XCTAssertEqual(library.groups[3].note, "These spots have no card for the panel")
        XCTAssertNil(library.groups[2].note)
        XCTAssertEqual(sum.note, "Works from the search field. It has no card for the panel.")
        XCTAssertNil(library.items.first { $0.id == "beta" }?.note)
        model.dragItem("sum", to: .zero)
        XCTAssertNil(model.carry)
    }

    func testBackAndForwardWalkThePagesYouVisited() async throws {
        try await arrange()
        model.show(tab: .store)

        let first = library.picked
        let other = try XCTUnwrap(library.items.last { $0.id != first }?.id)
        model.pick(other)
        XCTAssertTrue(library.canGoBack)
        model.goBack()
        XCTAssertEqual(library.picked, first)
        XCTAssertEqual(library.tab, .store)
        model.goForward()
        XCTAssertEqual(library.picked, other)
        XCTAssertFalse(library.canGoForward)
    }

    func testATileShowsItsPageBesideTheGrid() async throws {
        try await arrange()
        model.show(layout: .icon)

        model.pick("beta")

        XCTAssertEqual(library.picked, "beta")
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        XCTAssertEqual(library.shownLayout, .icon)
    }

    func testAStoreTileOpensItsAboutPage() async throws {
        try await arrange()
        model.show(tab: .store)

        model.pick("clock")

        XCTAssertEqual(library.picked, "clock")
        try await wait("the page of clock", until: { model.libraryStore?.page?.id == "clock" })
    }

    func testASearchFindsYourSpotsAndSettingsRowsInTheLibraryAndTheStoreInTheStoreAndPicksTheFirst() async throws {
        takeCalls()
        try await arrange()
        await model.settingsBook.read()
        model.show(layout: .icon)

        model.searchLibrary("clock")

        XCTAssertEqual(library.shownLayout, .list)
        XCTAssertEqual(library.groups.map(\.title), ["On the Panel", "Settings"])
        XCTAssertEqual(library.elsewhere, LibraryElsewhere(tab: .store, count: 1))
        XCTAssertEqual(library.items.map(\.id), ["clockwork", "clockwork/hands"])
        try await wait("the pick to follow the first result") { self.library.picked == "clockwork" }
        model.show(tab: .store)
        XCTAssertEqual(library.query, "clock")
        XCTAssertEqual(library.items.map(\.id), ["clock"])
        XCTAssertEqual(library.picked, "clock")
    }

    func testASectionFoldsKeepsItsRowsOutOfTheArrowsAndUnfoldsAgain() async throws {
        try await arrange()
        model.pick("account")

        model.fold("pinned")

        XCTAssertEqual(library.groups.first?.isFolded, true)
        XCTAssertEqual(library.picked, "account")
        _ = model.movePick(by: 1)
        XCTAssertFalse(library.groups.first?.items.contains { $0.id == library.picked } ?? true)
        model.fold("pinned")
        XCTAssertEqual(library.groups.first?.isFolded, false)
    }

    func testASettingsResultOpensItsPageAndMarksItsRow() async throws {
        takeCalls()
        try await arrange()
        await model.settingsBook.read()
        model.searchLibrary("hands")

        model.pick("clockwork/hands")

        XCTAssertEqual(model.settingsBook.page, .spotOf("clockwork"))
        XCTAssertEqual(model.settingsBook.target, "clockwork/hands")
    }

    func testEscClearsTheSearchAndStaysInArrange() async throws {
        try await arrange()
        let all = library.items.map(\.id)
        model.searchLibrary("beta")

        XCTAssertEqual(model.takeSearchKey(escape, editing: .none), .clear)

        XCTAssertEqual(library.query, "")
        XCTAssertEqual(library.items.map(\.id), all)
        XCTAssertEqual(model.arranging, .library)
    }
}
