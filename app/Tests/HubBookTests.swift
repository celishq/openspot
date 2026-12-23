import XCTest
@testable import OpenspotCore

@MainActor
final class HubBookTests: PanelCase {
    private var hub: HubBook {
        model.hub
    }

    private func openHub() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try script("beta", toml: "title = 'Beta'", "")
        await model.reload()
        model.openHub()
    }

    func testAnArrowPastAnEndOfTheListGoesRound() async throws {
        try await openHub()
        let rows = hub.groups.filter { !$0.isFolded }.flatMap(\.items).map(\.id)

        _ = model.movePick(by: -1)
        XCTAssertEqual(hub.picked, rows.last)
        _ = model.movePick(by: 1)
        XCTAssertEqual(hub.picked, rows.first)
    }

    func testArrangeOpensManageWithTheFirstRowPicked() async throws {
        try await openHub()

        XCTAssertEqual(Array(hub.installed.map(\.id).prefix(2)), ["alpha", "beta"])
        XCTAssertEqual(hub.picked, "alpha")
        XCTAssertEqual(model.settingsBook.page, .spotOf("alpha"))
        XCTAssertFalse(hub.isEmpty)
    }

    func testAnEmptyChoiceLeavesNoRowPickedUntilTheNextPick() async throws {
        try await openHub()

        model.choose([])

        XCTAssertNil(hub.picked)
        XCTAssertNil(hub.pickedItem)
        XCTAssertEqual(hub.choice.count, 0)
        model.takeHubItems()
        XCTAssertNil(hub.picked)
        model.pick("beta")
        XCTAssertEqual(hub.picked, "beta")
    }

    func testTheOverviewListsWhatNeedsYouEachUpdateAndAFewStorePicksWithNoFullAccess() {
        let url = URL(fileURLWithPath: "/tmp")
        func item(_ id: String, kind: HubListItem.Kind? = nil) -> HubListItem {
            HubListItem(id: id, kind: kind ?? .spot(Spot(id: id, name: id, url: url)), title: id, line: "")
        }
        var waiting = item("waiting")
        waiting.attention = .permission
        var old = item("old")
        old.standing.hasUpdate = true
        var wide = Spot(id: "wide", name: "Wide", url: url)
        wide.uses = [.fullAccess]
        var had = item("had", kind: .store(Spot(id: "had", name: "Had", url: url)))
        had.isInstalled = true
        let offered = ["one", "two", "three", "four"].map { item($0, kind: .store(Spot(id: $0, name: $0, url: url))) }

        let overview = HubOverview(installed: [item("calm"), waiting, old], store: [had, item("wide", kind: .store(wide))] + offered)

        XCTAssertEqual(overview.needsYou.map(\.id), ["waiting"])
        XCTAssertEqual(overview.updates.map(\.id), ["old"])
        XCTAssertEqual(overview.picks.map(\.id), ["one", "two", "three"])
        XCTAssertTrue(HubOverview(installed: [item("calm")], store: []).isEmpty)
    }

    func testAReopenShowsThePickAndTheScrollItWasLeftAtAndAnOpenForASpotPicksIt() async throws {
        try await openHub()
        model.pick("beta")
        hub.keep(listOffset: 120)

        model.closeHub(givesPanel: true)
        model.openHub()

        XCTAssertEqual(hub.picked, "beta")
        XCTAssertEqual(hub.listStart, .offset(120))
        model.closeHub(givesPanel: true)
        model.openPage(ofSpot: "alpha")
        XCTAssertEqual(hub.picked, "alpha")
        XCTAssertEqual(hub.listStart, .row("alpha"))
    }

    func testAReopenOfAListLeftAtItsTopStartsAtTheTopNotAtAnOffset() async throws {
        try await openHub()
        hub.keep(listOffset: 0)

        model.closeHub(givesPanel: true)
        model.openHub()

        XCTAssertEqual(hub.listStart, .top)
        hub.keep(listOffset: -12)
        model.closeHub(givesPanel: true)
        model.openHub()
        XCTAssertEqual(hub.listStart, .top)
    }

    func testATypedKeyGoesToTheSearchAndEscapeClearsTheSearchThenClosesTheWindow() async throws {
        try await openHub()
        let escape = ActionKey(name: "escape")

        XCTAssertEqual(hub.searchTurn(of: ActionKey(name: "a"), editing: .none), .focus)
        XCTAssertEqual(hub.searchTurn(of: ActionKey(name: "?"), editing: .none), .focus)
        XCTAssertNil(hub.searchTurn(of: ActionKey(name: "a"), editing: .text))
        XCTAssertNil(hub.searchTurn(of: ActionKey(name: " "), editing: .none))
        XCTAssertNil(hub.searchTurn(of: ActionKey(name: "f", isCommand: true), editing: .none))
        XCTAssertNil(hub.searchTurn(of: ActionKey(name: "down"), editing: .none))
        XCTAssertNil(hub.searchTurn(of: escape, editing: .text))
        model.searchHub("al")
        XCTAssertEqual(model.takeSearchKey(escape, editing: .none), .clear)
        XCTAssertEqual(hub.query, "")
        XCTAssertEqual(model.takeSearchKey(escape, editing: .none), .close)
        XCTAssertFalse(model.isArranging)
    }

    func testALetterTypedInTheSearchIsTypingWhileEscapeTheArrowsAndReturnKeepTheirTurns() async throws {
        try await openHub()

        XCTAssertNil(hub.searchTurn(of: ActionKey(name: "a"), editing: .search))
        XCTAssertNil(hub.searchTurn(of: ActionKey(name: "?"), editing: .search))
        XCTAssertEqual(hub.searchTurn(of: ActionKey(name: "escape"), editing: .search), .close)
        model.searchHub("al")
        XCTAssertEqual(hub.searchTurn(of: ActionKey(name: "down"), editing: .search), .follow)
        XCTAssertEqual(hub.searchTurn(of: ActionKey(name: "return"), editing: .search), .follow)
        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "escape"), editing: .search), .clear)
        XCTAssertEqual(hub.query, "")
    }

    func testALetterTypedOutsideTheSearchAsksTheSearchToTakeFocusAndALetterInsideAsksNothing() async throws {
        try await openHub()
        let start = hub.searchFocus

        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "a"), editing: .none), .focus)
        XCTAssertEqual(hub.searchFocus, start + 1)
        XCTAssertNil(model.takeSearchKey(ActionKey(name: "l"), editing: .search))
        XCTAssertEqual(hub.searchFocus, start + 1)
    }

    func testTheWindowTitleIsTheHubTheResultsOrTheOpenedSpotAndAPickTellsNoReaderOfIt() async throws {
        try await openHub()
        XCTAssertEqual(hub.title, "Hub")
        nonisolated(unsafe) var told = 0
        withObservationTracking { _ = hub.title } onChange: { told += 1 }

        model.pick("beta")

        XCTAssertEqual(told, 0)
        model.searchHub("al")
        XCTAssertEqual(hub.title, "Results")
        model.searchHub("")
        XCTAssertEqual(hub.title, "Hub")
    }

    func testTheSettingsTabListsTheAccountThenOpenspotsSettingsInGroupsByWhatTheyDecide() async throws {
        try await openHub()
        model.show(tab: .settings)
        let pages = [["openspot:account"], ["openspot:general", "openspot:look"], ["openspot:keyboard", "openspot:context-menu"], ["openspot:channels", "openspot:access"], ["openspot:developer"]]

        XCTAssertEqual(hub.groups.map { $0.items.map(\.id) }, pages)
        XCTAssertEqual(hub.groups.map(\.title), ["", "", "", "", ""])
        XCTAssertEqual(Array(hub.items.map(\.title)), ["Sign In", "General", "Appearance", "Keyboard", "Context Menu", "Channels", "Privacy", "Developer"])
        XCTAssertEqual(hub.items.first?.line, "Openspot Account")
        XCTAssertFalse(hub.installed.contains { $0.id == "openspot:account" })
        model.show(grouping: .location)
        XCTAssertEqual(hub.groups.map { $0.items.map(\.id) }, pages)
    }

    func testEachOfOpenspotsSettingsIsItsOwnRowWithItsOwnPage() async throws {
        try await openHub()
        model.show(tab: .settings)

        model.pick("openspot:keyboard")

        XCTAssertEqual(model.settingsBook.page, .top(.keyboard))
        model.pick("openspot:access")
        XCTAssertEqual(model.settingsBook.page, .access)
        model.pick("openspot:general")
        XCTAssertEqual(model.settingsBook.page, .general)
    }

    func testASearchKeepsOnlyThePagesThatMatchIt() async throws {
        try await openHub()
        model.show(tab: .settings)

        model.searchHub("keyboard")

        XCTAssertTrue(hub.items.contains { $0.id == "openspot:keyboard" })
        XCTAssertFalse(hub.items.contains { $0.id == "openspot:general" || $0.id == "openspot:account" })
        model.searchHub("")
        XCTAssertEqual(hub.items.first?.id, "openspot:account")
        XCTAssertTrue(hub.items.contains { $0.id == "openspot:context-menu" })
    }

    func testTheShownTitleIsThePickedItems() async throws {
        try await openHub()

        model.pick("beta")
        XCTAssertEqual(hub.shownTitle, "Beta")
        model.pick("alpha")
        XCTAssertEqual(hub.shownTitle, "Alpha")
    }

    func testAClickPicksARowAndItsPageAndAPointerNeverDoes() async throws {
        try await openHub()

        model.pick("beta")

        XCTAssertEqual(hub.picked, "beta")
        XCTAssertEqual(hub.pickedItem?.title, "Beta")
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        model.pick("alpha")
        XCTAssertEqual(model.settingsBook.page, .spotOf("alpha"))
    }

    func testTheAccountIsARowOfTheList() async throws {
        try await openHub()
        model.show(tab: .settings)

        model.pick("openspot:account")

        XCTAssertEqual(hub.picked, "openspot:account")
        XCTAssertEqual(model.settingsBook.page, .account)
    }

    func testCommandCommaSelectsGeneral() async throws {
        await model.reload()

        XCTAssertTrue(model.openSettings())

        XCTAssertTrue(model.isHubOpen)
        XCTAssertEqual(hub.picked, "openspot:general")
        XCTAssertEqual(model.settingsBook.page, .general)
    }

    func testCommandCommaOnACardOpensManageAtItsRowAtSettings() async throws {
        try script("alpha", toml: "title = 'Alpha'", "printf 'item=a\\ntitle=A\\n'")
        try script("beta", toml: "title = 'Beta'", "printf 'item=b\\ntitle=B\\n'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "beta" }))

        XCTAssertTrue(model.handleKey(ActionKey(name: ",", isCommand: true)))

        XCTAssertTrue(model.isHubOpen)
        XCTAssertEqual(hub.picked, "beta")
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
    }

    func testRemoveFromPanelMovesTheRowOffThePanelAndAddToPanelBringsItBack() async throws {
        try await openHub()
        model.pick("beta")
        XCTAssertEqual(hub.pickedItem?.panel, .on)

        model.setOnPanel(false, of: [try XCTUnwrap(hub.picked)])

        XCTAssertEqual(hub.pickedItem?.panel, .off)
        XCTAssertFalse(model.visible.contains { $0.id == "beta" })
        model.setOnPanel(true, of: [try XCTUnwrap(hub.picked)])
        XCTAssertEqual(hub.pickedItem?.panel, .on)
        XCTAssertTrue(model.visible.contains { $0.id == "beta" })
    }

    func testManageKeepsItsPickWhenArrangeEnds() async throws {
        try await openHub()
        model.pick("beta")

        model.closeHub(givesPanel: true)

        XCTAssertFalse(model.settingsBook.isOpen)
        model.openHub()
        XCTAssertEqual(hub.picked, "beta")
    }

    func testAPickInTheListSelectsItsCardOnTheOnePanelSelectionThatThePointerThenMoves() async throws {
        try await openHub()
        let alpha = try XCTUnwrap(model.placements.first { model.visible[$0.index].id == "alpha" })
        model.point(at: .panel(CGPoint(x: alpha.rect.midX, y: alpha.rect.midY)))

        model.pick("beta")

        XCTAssertEqual(model.selectedEntry?.id, "beta")
        model.point(at: .panel(CGPoint(x: alpha.rect.midX, y: alpha.rect.midY)))
        XCTAssertEqual(model.selectedEntry?.id, "alpha")
        XCTAssertEqual(hub.picked, "beta")
    }

    func testNewSpotLeavesTheHubForTheFormThatMakesASpot() async throws {
        try "#!/bin/sh\nprintf 'text=t\\nvalue=Describe it\\n'\n".writeScript(to: core.appendingPathComponent("openspot.spot/new.sh"), toml: "title = 'New spot'\nplaces = []\n\n\(TestSpot.sheet)")
        try await openHub()

        model.openNewSpot()

        try await wait("the form of New spot") { self.model.openSheetID == "openspot/new" }
        XCTAssertFalse(model.isArranging)
    }

    func testAPickOffThePanelLeavesNoCardSelectedUntilThePointerSelectsOne() async throws {
        try await openHub()
        model.pick("beta")
        XCTAssertEqual(model.selectedEntry?.id, "beta")

        model.setOnPanel(false, of: [try XCTUnwrap(hub.picked)])

        XCTAssertNil(model.selectedEntry)
        model.pick("alpha")
        XCTAssertEqual(model.selectedEntry?.id, "alpha")
        model.pick("beta")
        XCTAssertNil(model.selectedEntry)
        let alpha = try XCTUnwrap(model.placements.first { model.visible[$0.index].id == "alpha" })
        model.point(at: .panel(CGPoint(x: alpha.rect.midX, y: alpha.rect.midY)))
        XCTAssertEqual(model.selectedEntry?.id, "alpha")
        model.pick("beta")
        model.moveSelection(dx: 1, dy: 0)
        XCTAssertEqual(model.selection, model.firstCard)
    }
}
