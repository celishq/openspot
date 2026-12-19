import XCTest
@testable import OpenspotCore

@MainActor
final class HubGridTests: PanelCase {
    private var hub: HubBook {
        model.hub
    }

    override func setUpFolder() throws {
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\ndetail = 'Tells the time'")
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'")
        try keepStore()
    }

    private func arrange() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try script("beta", toml: "title = 'Beta'", "")
        try script("clockwork", toml: "title = 'Clockwork'\n[settings]\nhands = { type = 'text', title = 'Clock hands' }", "")
        await model.reload()
        model.arrange()
        try await wait("Discover lists the store", until: { hub.store.count == 2 })
    }

    func testTheHubStartsInListAndKeepsItsViewAndGroupingUntilTheAppQuits() async throws {
        try await arrange()
        XCTAssertEqual(hub.shownLayout, .list)

        model.show(layout: .icon)
        model.show(grouping: .location)
        model.endArranging(moving: false)
        model.arrange()

        XCTAssertEqual(hub.layout, .icon)
        XCTAssertEqual(hub.grouping, .location)
    }

    func testSettingsIsAlwaysAListAndLeavesTheViewOfTheOtherTabs() async throws {
        try await arrange()
        model.show(layout: .icon)

        model.show(tab: .settings)

        XCTAssertEqual(hub.shownLayout, .list)
        XCTAssertFalse(hub.offersLayouts)

        XCTAssertTrue(model.handleKey(ActionKey(name: "1", isCommand: true)))
        model.show(tab: .spots)

        XCTAssertEqual(hub.shownLayout, .icon)
        XCTAssertTrue(hub.offersLayouts)
    }

    func testTheNarrowestListColumnHoldsTwoTilesOfTheGrid() {
        let room = HubColumns.listWidths.lowerBound - 2 * SpotTokens.hubMargin
        XCTAssertGreaterThanOrEqual(room, 2 * SpotTokens.hubTileLeast + SpotTokens.hubTileGap)
        XCTAssertLessThan(SpotTokens.hubTileLeast, SpotTokens.hubTile)
    }

    func testGroupByLocationListsOpenspotAboveYourSpots() async throws {
        try await arrange()

        model.show(grouping: .location)

        XCTAssertEqual(hub.groups.map(\.title), ["Your Spots"])
        XCTAssertEqual(hub.items.map(\.id), hub.groups.flatMap { $0.items.map(\.id) })
    }

    func testTheHubIsGroupedByThePanelBelowOpenspotsOwnRows() async throws {
        try await arrange()
        model.pick("beta")
        model.setOnPanel(false, of: [try XCTUnwrap(hub.picked)])

        XCTAssertEqual(hub.grouping, .panel)
        XCTAssertEqual(hub.groups.map(\.title), ["On the Panel", "Off the Panel"])
        XCTAssertTrue(hub.groups[1].items.contains { $0.id == "beta" })
        XCTAssertFalse(hub.groups[0].items.contains { $0.id == "beta" })
    }

    func testASpotThatWorksInTheBackgroundIsListedLastInTheBackground() async throws {
        try TestSpot(toml: "title = 'Last'\nplaces = []\nuses = { windows = '' }\n[on]\n\"openspot.window.close\" = true", body: "").write(to: spots.spotFile("last"))
        try await arrange()

        XCTAssertEqual(hub.groups.last?.title, "In the Background")
        XCTAssertEqual(hub.groups.last?.items.map(\.id), ["last"])
    }

    func testASpotThatLivesOnlyInTheSearchFieldIsListedInSearchAfterOffThePanelAndCannotGoOnThePanel() async throws {
        try script("sum", toml: "title = 'Sum'\nplaces = []\n[on]\nsearch = true", "")
        try await arrange()
        model.pick("beta")
        model.setOnPanel(false, of: [try XCTUnwrap(hub.picked)])

        XCTAssertEqual(hub.groups.map(\.title), ["On the Panel", "Off the Panel", "In Search"])
        XCTAssertEqual(hub.groups[2].items.map(\.id), ["sum"])
        XCTAssertFalse(hub.groups[1].items.contains { $0.id == "sum" })
        let sum = try XCTUnwrap(hub.items.first { $0.id == "sum" })
        XCTAssertTrue(sum.isInSearch)
        XCTAssertNil(sum.panelAct)
        XCTAssertEqual(hub.groups[2].note, "These spots have no card for the panel")
        XCTAssertNil(hub.groups[1].note)
        XCTAssertEqual(sum.note, "Works from the search field. It has no card for the panel.")
        XCTAssertNil(hub.items.first { $0.id == "beta" }?.note)
        model.dragItem("sum", to: .zero)
        XCTAssertNil(model.carry)
    }

    func testATileShowsItsPageBesideTheGrid() async throws {
        try await arrange()
        model.show(layout: .icon)

        model.pick("beta")

        XCTAssertEqual(hub.picked, "beta")
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        XCTAssertEqual(hub.shownLayout, .icon)
    }

    func testAStoreTileOpensItsAboutPage() async throws {
        try await arrange()
        model.show(tab: .store)

        model.pick("clock")

        XCTAssertEqual(hub.picked, "clock")
        try await wait("the page of clock", until: { model.hubStore?.page?.id == "clock" })
    }

    func testASearchFindsYourSpotsAndSettingsRowsInTheHubAndTheStoreInTheStoreAndPicksTheFirst() async throws {
        takeCalls()
        try await arrange()
        await model.settingsBook.read()
        model.show(layout: .icon)

        model.searchHub("clock")

        XCTAssertEqual(hub.shownLayout, .list)
        XCTAssertEqual(hub.groups.map(\.title), ["On the Panel"])
        XCTAssertEqual(hub.items.map(\.id), ["clockwork"])
        try await wait("the pick to follow the first result") { self.hub.picked == "clockwork" }
        model.show(tab: .store)
        XCTAssertEqual(hub.query, "clock")
        XCTAssertEqual(hub.items.map(\.id), ["clock"])
        XCTAssertEqual(hub.picked, "clock")
        model.show(tab: .settings)
        XCTAssertEqual(hub.groups.map(\.title), ["Settings"])
        XCTAssertEqual(hub.items.map(\.id), ["clockwork/hands"])
    }

    func testASectionFoldsKeepsItsRowsOutOfTheArrowsAndUnfoldsAgain() async throws {
        try await arrange()
        model.setOnPanel(false, of: ["beta"])
        model.pick("alpha")
        let group = try XCTUnwrap(hub.groups.first?.id)

        model.fold(group)

        XCTAssertEqual(hub.groups.first?.isFolded, true)
        XCTAssertEqual(hub.picked, "alpha")
        _ = model.movePick(by: 1)
        XCTAssertFalse(hub.groups.first?.items.contains { $0.id == hub.picked } ?? true)
        model.fold(group)
        XCTAssertEqual(hub.groups.first?.isFolded, false)
    }

    func testASettingsResultOpensItsPageAndMarksItsRow() async throws {
        takeCalls()
        try await arrange()
        await model.settingsBook.read()
        model.show(tab: .settings)
        model.searchHub("hands")

        model.pick("clockwork/hands")

        XCTAssertEqual(model.settingsBook.page, .spotOf("clockwork"))
        XCTAssertEqual(model.settingsBook.target, "clockwork/hands")
    }
}
