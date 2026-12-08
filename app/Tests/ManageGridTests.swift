import XCTest
@testable import OpenspotCore

@MainActor
final class ManageGridTests: PanelCase {
    private var manage: ManageBook {
        model.manage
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
        try await wait("Discover lists the store", until: { manage.store.count == 2 })
    }

    func testTheLibraryStartsInListAndKeepsItsViewAndGroupingUntilTheAppQuits() async throws {
        try await arrange()
        XCTAssertEqual(manage.shownLayout, .list)

        model.show(layout: .icon)
        model.show(grouping: .location)
        model.endArranging(moving: false)
        model.arrange()

        XCTAssertEqual(manage.layout, .icon)
        XCTAssertEqual(manage.grouping, .location)
    }

    func testTheNarrowestListColumnHoldsTwoTilesOfTheGrid() {
        let room = SpotTokens.manageContentMin - 2 * SpotTokens.pageMargin
        XCTAssertGreaterThanOrEqual(room, 2 * SpotTokens.manageTileLeast + SpotTokens.manageTileGap)
        XCTAssertLessThan(SpotTokens.manageTileLeast, SpotTokens.manageTile)
    }

    func testGroupByLocationSplitsYourSpotsAboveTheStore() async throws {
        try await arrange()

        model.show(grouping: .location)

        XCTAssertEqual(manage.groups.map(\.title), ["Openspot", "Your Spots", "Store"])
        XCTAssertEqual(manage.items.map(\.id), manage.groups.flatMap { $0.items.map(\.id) })
    }

    func testAllIsGroupedByThePanelFirstUnderOpenspotsOwnRowsAndAboveTheStore() async throws {
        try await arrange()
        model.pick("beta")
        model.removePickedFromPanel()

        XCTAssertEqual(manage.grouping, .panel)
        XCTAssertEqual(manage.groups.map(\.title), ["Openspot", "On the Panel", "Off the Panel", "Store"])
        XCTAssertTrue(manage.groups[2].items.contains { $0.id == "beta" })
        XCTAssertFalse(manage.groups[1].items.contains { $0.id == "beta" })
    }

    func testASpotThatLivesOnlyInTheSearchFieldIsListedInSearchAfterOffThePanelAndCannotGoOnThePanel() async throws {
        try script("sum", toml: "title = 'Sum'\nplaces = []\n[on]\nsearch = true", "")
        try await arrange()
        model.pick("beta")
        model.removePickedFromPanel()

        XCTAssertEqual(manage.groups.map(\.title), ["Openspot", "On the Panel", "Off the Panel", "In Search", "Store"])
        XCTAssertEqual(manage.groups[3].items.map(\.id), ["sum"])
        XCTAssertFalse(manage.groups[2].items.contains { $0.id == "sum" })
        let sum = try XCTUnwrap(manage.items.first { $0.id == "sum" })
        XCTAssertTrue(sum.isInSearch)
        XCTAssertNil(sum.panelAct)
        XCTAssertEqual(manage.groups[3].note, "These spots work from the search field. They have no card for the panel.")
        XCTAssertNil(manage.groups[2].note)
        XCTAssertEqual(sum.note, "Works from the search field. It has no card for the panel.")
        XCTAssertNil(manage.items.first { $0.id == "beta" }?.note)
        model.dragItem("sum", to: .zero)
        XCTAssertNil(model.carry)
    }

    func testBackAndForwardWalkThePagesYouVisited() async throws {
        try await arrange()

        model.openItem("clock")
        XCTAssertTrue(manage.canGoBack)
        model.goBack()
        XCTAssertNil(manage.opened)
        XCTAssertFalse(manage.canGoBack)
        model.goForward()
        XCTAssertEqual(manage.opened, "clock")
        XCTAssertFalse(manage.canGoForward)
    }

    func testATileOpensItsPageInPlaceAndBackReturnsToTheGrid() async throws {
        try await arrange()
        model.show(layout: .icon)

        model.openItem("beta")

        XCTAssertEqual(manage.opened, "beta")
        XCTAssertEqual(manage.picked, "beta")
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        model.closeItem()
        XCTAssertNil(manage.opened)
        XCTAssertEqual(manage.shownLayout, .icon)
    }

    func testAStoreTileOpensItsAboutPage() async throws {
        try await arrange()

        model.openItem("clock")

        XCTAssertEqual(manage.opened, "clock")
        try await wait("the page of clock", until: { model.arrangeStore?.page?.id == "clock" })
    }

    func testASearchFindsYourSpotsAndSettingsRowsInTheLibraryAndTheStoreInTheStoreAndPicksTheFirst() async throws {
        takeCalls()
        try await arrange()
        await model.settingsBook.read()
        model.show(layout: .icon)

        model.searchManage("clock")

        XCTAssertEqual(manage.shownLayout, .list)
        XCTAssertEqual(manage.groups.map(\.title), ["Your Spots", "Settings"])
        XCTAssertEqual(manage.found.yours.map(\.id), ["clockwork"])
        XCTAssertEqual(manage.found.store.map(\.id), ["clock"])
        XCTAssertEqual(manage.found.settings.map(\.id), ["clockwork/hands"])
        XCTAssertEqual(manage.items.map(\.id), ["clockwork", "clockwork/hands"])
        XCTAssertEqual(manage.picked, "clockwork")
        model.show(tab: .store)
        XCTAssertEqual(manage.query, "clock")
        XCTAssertEqual(manage.items.map(\.id), ["clock"])
        XCTAssertEqual(manage.picked, "clock")
    }

    func testASectionFoldsKeepsItsRowsOutOfTheArrowsAndUnfoldsAgain() async throws {
        try await arrange()
        model.pick("account")

        model.fold("pinned")

        XCTAssertEqual(manage.groups.first?.isFolded, true)
        XCTAssertEqual(manage.picked, "account")
        _ = model.movePick(by: 1)
        XCTAssertFalse(manage.groups.first?.items.contains { $0.id == manage.picked } ?? true)
        model.fold("pinned")
        XCTAssertEqual(manage.groups.first?.isFolded, false)
    }

    func testASettingsResultOpensItsPageAndMarksItsRow() async throws {
        takeCalls()
        try await arrange()
        await model.settingsBook.read()
        model.searchManage("hands")

        model.pick("clockwork/hands")

        XCTAssertEqual(model.settingsBook.page, .spotOf("clockwork"))
        XCTAssertEqual(model.settingsBook.target, "clockwork/hands")
    }

    func testAllListsYourSpotsThenTheStoreSpotsYouDoNotHave() async throws {
        try await arrange()

        XCTAssertEqual(manage.groups.last?.title, "Store")
        XCTAssertEqual(manage.groups.last?.items.map(\.id), ["clock", "paste"])
        model.show(grouping: .location)
        XCTAssertEqual(manage.groups.dropFirst().first?.items.first?.id, "alpha")
        XCTAssertEqual(manage.groups.map(\.title), ["Openspot", "Your Spots", "Store"])
    }

    func testEscClearsTheSearchAndStaysInArrange() async throws {
        try await arrange()
        let all = manage.items.map(\.id)
        model.searchManage("beta")

        XCTAssertEqual(model.takeSearchKey(escape, isTyping: false), .clear)

        XCTAssertEqual(manage.query, "")
        XCTAssertEqual(manage.items.map(\.id), all)
        XCTAssertEqual(model.arranging, .full)
    }
}
