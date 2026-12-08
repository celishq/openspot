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
        try await wait("Discover lists the store", until: { manage.items(of: .store).count == 2 })
    }

    func testTheStoreStartsInIconsAndEachOtherPlaceInList() async throws {
        try await arrange()

        XCTAssertEqual(manage.layout(of: .store), .icon)
        XCTAssertEqual(manage.layout(of: .installed), .list)
        model.open(place: .store)
        XCTAssertEqual(manage.shownLayout, .icon)
    }

    func testTheViewIsKeptPerPlaceUntilTheAppQuits() async throws {
        try await arrange()

        model.show(layout: .icon)
        model.open(place: .store)
        model.show(layout: .list)
        model.open(place: .running)

        XCTAssertEqual(manage.layout, .list)
        model.endArranging(moving: false)
        model.arrange()
        XCTAssertEqual(manage.place, .installed)
        XCTAssertEqual(manage.layout, .icon)
        XCTAssertEqual(manage.layout(of: .store), .list)
    }

    func testGroupByLocationSplitsInstalledAndIsKeptPerPlace() async throws {
        try await arrange()

        model.show(grouping: .location)

        XCTAssertEqual(manage.groups.map(\.title), ["Openspot", "Your Spots", "Store"])
        XCTAssertEqual(manage.items.map(\.id), manage.groups.flatMap { $0.items.map(\.id) })
        model.open(place: .store)
        XCTAssertEqual(manage.grouping, .none)
        XCTAssertEqual(manage.groups.map(\.id), ["pinned", ""])
        model.open(place: .installed)
        XCTAssertEqual(manage.grouping, .location)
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

    func testBackAndForwardWalkThePlacesAndPagesYouVisited() async throws {
        try await arrange()

        model.open(place: .store)
        model.openItem("clock")
        XCTAssertTrue(manage.canGoBack)
        model.goBack()
        XCTAssertEqual(manage.place, .store)
        XCTAssertNil(manage.opened)
        model.goBack()
        XCTAssertEqual(manage.place, .installed)
        XCTAssertFalse(manage.canGoBack)
        model.goForward()
        model.goForward()
        XCTAssertEqual(manage.place, .store)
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
        model.open(place: .store)

        model.openItem("clock")

        XCTAssertEqual(manage.opened, "clock")
        try await wait("the page of clock", until: { model.arrangeStore?.page?.id == "clock" })
    }

    func testASearchFindsYourSpotsTheStoreAndSettingsRowsAndPicksTheFirst() async throws {
        takeCalls()
        try await arrange()
        await model.settingsBook.read()
        model.show(layout: .icon)

        model.searchManage("clock")

        XCTAssertEqual(manage.shownLayout, .list)
        XCTAssertEqual(manage.groups.map(\.title), ["Your Spots", "Openspot Store", "Settings"])
        XCTAssertEqual(manage.found.yours.map(\.id), ["clockwork"])
        XCTAssertEqual(manage.found.store.map(\.id), ["clock"])
        XCTAssertEqual(manage.found.settings.map(\.id), ["clockwork/hands"])
        XCTAssertEqual(manage.items.map(\.id), ["clockwork", "clock", "clockwork/hands"])
        XCTAssertEqual(manage.picked, "clockwork")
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

    func testAFilterShowsOnlyItsSpotsUnderThePinnedRowsAndASearchFindsOnlyWithinItAndThePinnedRowsItMatches() async throws {
        takeCalls()
        try await arrange()
        await model.settingsBook.read()

        model.open(place: .store)

        XCTAssertEqual(manage.items.map(\.id), ["account", "openspot:general", "openspot:keyboard", "openspot:look", "openspot:access", "openspot:context-menu", "clock", "paste"])
        XCTAssertEqual(manage.picked, "clock")
        model.searchManage("pas")
        XCTAssertEqual(manage.items.map(\.id), ["paste"])
        XCTAssertEqual(manage.picked, "paste")
        model.searchManage("clockwork")
        XCTAssertEqual(manage.items.map(\.id), [])
        XCTAssertTrue(manage.isEmpty)
    }

    func testEscClearsTheSearchAndStaysInArrange() async throws {
        try await arrange()
        let all = manage.items.map(\.id)
        model.searchManage("beta")

        XCTAssertTrue(model.handleKey(escape))

        XCTAssertEqual(manage.query, "")
        XCTAssertEqual(manage.items.map(\.id), all)
        XCTAssertEqual(model.arranging, .full)
    }
}
