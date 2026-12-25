import XCTest
@testable import OpenspotCore

@MainActor
final class HubGridTests: PanelCase {
    override func setUpFolder() throws {
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\ndetail = 'Tells the time'")
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'")
        try keepStore()
    }

    private func openHub() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try script("beta", toml: "title = 'Beta'", "")
        try script("clockwork", toml: "title = 'Clockwork'\n[settings]\nhands = { type = 'text', title = 'Clock hands' }", "")
        await model.reload()
        model.openHub()
        try await wait("Discover lists the store", until: { hub.store.count == 2 })
    }

    func testTheHubStartsInListAndKeepsItsViewAndGroupingUntilTheAppQuits() async throws {
        try await openHub()
        XCTAssertEqual(hub.shownLayout, .list)

        model.show(layout: .grid)
        model.show(grouping: .location)
        model.closeHub(givesPanel: true)
        model.openHub()

        XCTAssertEqual(hub.layout, .grid)
        XCTAssertEqual(hub.grouping, .location)
    }

    func testSettingsIsAlwaysAListAndLeavesTheViewOfTheOtherTabs() async throws {
        try await openHub()
        model.show(layout: .grid)

        model.show(tab: .settings)

        XCTAssertEqual(hub.shownLayout, .list)
        XCTAssertFalse(hub.offersLayouts)

        model.show(tab: .spots)

        XCTAssertEqual(hub.shownLayout, .grid)
        XCTAssertTrue(hub.offersLayouts)
    }

    func testTheNarrowestListColumnHoldsTwoTilesOfTheGrid() {
        let room = HubColumns.listWidths.lowerBound - 2 * SpotTokens.hubMargin
        XCTAssertGreaterThanOrEqual(room, 2 * SpotTokens.hubTileLeast + SpotTokens.hubTileGap)
        XCTAssertLessThan(SpotTokens.hubTileLeast, SpotTokens.hubTile)
    }

    func testGroupByLocationListsOpenspotAboveYourSpots() async throws {
        try await openHub()

        model.show(grouping: .location)

        XCTAssertEqual(hub.groups.map(\.title), ["Your Spots"])
        XCTAssertEqual(hub.items.map(\.id), hub.groups.flatMap { $0.items.map(\.id) })
    }

    func testTheHubIsGroupedByThePanelBelowOpenspotsOwnRows() async throws {
        try await openHub()
        model.pick("beta")
        model.setOnPanel(false, of: [try XCTUnwrap(hub.picked)])

        XCTAssertEqual(hub.grouping, .panel)
        XCTAssertEqual(hub.groups.map(\.title), ["On the Panel", "Off the Panel"])
        XCTAssertTrue(hub.groups[1].items.contains { $0.id == "beta" })
        XCTAssertFalse(hub.groups[0].items.contains { $0.id == "beta" })
    }

    func testASpotThatWorksInTheBackgroundIsListedLastInTheBackground() async throws {
        try TestSpot(toml: "title = 'Last'\nplaces = []\nuses = { windows = '' }\n[on]\n\"openspot.window.close\" = true", body: "").write(to: spots.spotFile("last"))
        try await openHub()

        XCTAssertEqual(hub.groups.last?.title, "In the Background")
        XCTAssertEqual(hub.groups.last?.items.map(\.id), ["last"])
    }

    func testASpotThatLivesOnlyInTheSearchFieldIsListedInSearchAfterOffThePanelAndCannotGoOnThePanel() async throws {
        try script("sum", toml: "title = 'Sum'\nplaces = []\n[on]\nsearch = true", "")
        try await openHub()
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
        try await openHub()
        model.show(layout: .grid)

        model.pick("beta")

        XCTAssertEqual(hub.picked, "beta")
        XCTAssertEqual(model.openPage, .spotOf("beta"))
        XCTAssertEqual(hub.shownLayout, .grid)
    }

    func testASearchFindsYourSpotsAndSettingsRowsInTheHubAndTheStoreInTheStoreAndPicksTheFirst() async throws {
        takeCalls()
        try await openHub()
        await model.settingsBook.read()
        model.show(layout: .grid)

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
        try await openHub()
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
        try await openHub()
        await model.settingsBook.read()
        model.show(tab: .settings)
        model.searchHub("hands")

        model.pick("clockwork/hands")

        XCTAssertEqual(model.openPage, .spotOf("clockwork"))
        XCTAssertEqual(model.settingsBook.target, "clockwork/hands")
    }

    func testAShiftClickTakesNoRowOfAFoldedSection() async throws {
        try await openHub()
        model.setOnPanel(false, of: ["beta"])
        let group = try XCTUnwrap(hub.groups.first)
        XCTAssertGreaterThan(group.items.count, 1)
        model.pick(group.items[0].id)
        model.fold(group.id)

        model.extendPick(to: "beta")

        XCTAssertEqual(hub.chosen, ["beta"])
    }
}
