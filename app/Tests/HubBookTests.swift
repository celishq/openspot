import XCTest
@testable import OpenspotCore

@MainActor
final class HubBookTests: PanelCase {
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
        XCTAssertEqual(hub.selection.picked, rows.last)
        _ = model.movePick(by: 1)
        XCTAssertEqual(hub.selection.picked, rows.first)
    }

    func testArrangeOpensManageWithTheFirstRowPicked() async throws {
        try await openHub()

        XCTAssertEqual(Array(hub.own.map(\.id).prefix(2)), ["alpha", "beta"])
        XCTAssertEqual(hub.selection.picked, "alpha")
        XCTAssertEqual(model.openPage, .spotOf("alpha"))
        XCTAssertFalse(hub.isEmpty)
    }

    func testAnEmptyChoiceLeavesNoRowPickedUntilTheNextPick() async throws {
        try await openHub()

        model.choose([])

        XCTAssertNil(hub.selection.picked)
        XCTAssertNil(hub.pickedItem)
        XCTAssertEqual(hub.selection.choice.count, 0)
        model.takeHubItems()
        XCTAssertNil(hub.selection.picked)
        model.pick("beta")
        XCTAssertEqual(hub.selection.picked, "beta")
    }

    func testTheOverviewListsWhatNeedsYouEachUpdateAndAFewStorePicksWithNoFullAccess() {
        let url = URL(fileURLWithPath: "/tmp")
        func item(_ id: String, kind: HubListItem.Kind? = nil) -> HubListItem {
            HubListItem(id: id, kind: kind ?? .own(HubOwnSpot(Spot(id: id, name: id, url: url))), title: id, line: "")
        }
        var waiting = item("waiting")
        waiting.own?.needsPermission = true
        var old = item("old")
        old.own?.status.hasUpdate = true
        var wide = Spot(id: "wide", name: "Wide", url: url)
        wide.uses = [.fullAccess]
        var had = item("had", kind: .store(HubStoreSpot(Spot(id: "had", name: "Had", url: url))))
        had.store?.isInstalled = true
        let store = ["one", "two", "three", "four"].map { item($0, kind: .store(HubStoreSpot(Spot(id: $0, name: $0, url: url)))) }

        let overview = HubOverview(own: [item("calm"), waiting, old], store: [had, item("wide", kind: .store(HubStoreSpot(wide)))] + store)

        XCTAssertEqual(overview.needsYou.map(\.id), ["waiting"])
        XCTAssertEqual(overview.updates.map(\.id), ["old"])
        XCTAssertEqual(overview.picks.map(\.id), ["one", "two", "three"])
        XCTAssertTrue(HubOverview(own: [item("calm")], store: []).isEmpty)
    }

    func testAReopenShowsThePickAndTheScrollItWasLeftAtAndAnOpenForASpotPicksIt() async throws {
        try await openHub()
        model.pick("beta")
        hub.keep(listOffset: 120)

        model.closeHub(givesPanel: true)
        XCTAssertFalse(model.settingsBook.isOpen)
        model.openHub()

        XCTAssertEqual(hub.selection.picked, "beta")
        XCTAssertEqual(hub.listStart, .offset(120))
        model.closeHub(givesPanel: true)
        model.openPage(ofSpot: "alpha")
        XCTAssertEqual(hub.selection.picked, "alpha")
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

        XCTAssertEqual(hub.search.turn(of: ActionKey(name: "a"), editing: .none, isFieldShown: true), .focus)
        XCTAssertEqual(hub.search.turn(of: ActionKey(name: "?"), editing: .none, isFieldShown: true), .focus)
        XCTAssertNil(hub.search.turn(of: ActionKey(name: "a"), editing: .text, isFieldShown: true))
        XCTAssertNil(hub.search.turn(of: ActionKey(name: " "), editing: .none, isFieldShown: true))
        XCTAssertNil(hub.search.turn(of: ActionKey(name: "f", isCommand: true), editing: .none, isFieldShown: true))
        XCTAssertNil(hub.search.turn(of: ActionKey(name: "down"), editing: .none, isFieldShown: true))
        XCTAssertNil(hub.search.turn(of: escape, editing: .text, isFieldShown: true))
        model.searchHub("al")
        XCTAssertEqual(model.takeSearchKey(escape, editing: .none), .clear)
        XCTAssertEqual(hub.search.query, "")
        XCTAssertEqual(model.takeSearchKey(escape, editing: .none), .close)
        XCTAssertFalse(model.isArranging)
    }

    func testALetterTypedInTheSearchIsTypingWhileEscapeTheArrowsAndReturnKeepTheirTurns() async throws {
        try await openHub()

        XCTAssertNil(hub.search.turn(of: ActionKey(name: "a"), editing: .search, isFieldShown: true))
        XCTAssertNil(hub.search.turn(of: ActionKey(name: "?"), editing: .search, isFieldShown: true))
        XCTAssertEqual(hub.search.turn(of: ActionKey(name: "escape"), editing: .search, isFieldShown: true), .close)
        model.searchHub("al")
        XCTAssertEqual(hub.search.turn(of: ActionKey(name: "down"), editing: .search, isFieldShown: true), .follow)
        XCTAssertEqual(hub.search.turn(of: ActionKey(name: "return"), editing: .search, isFieldShown: true), .follow)
        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "escape"), editing: .search), .clear)
        XCTAssertEqual(hub.search.query, "")
    }

    func testALetterTypedOutsideTheSearchAsksTheSearchToTakeFocusAndALetterInsideAsksNothing() async throws {
        try await openHub()
        let start = hub.search.focus

        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "a"), editing: .none), .focus)
        XCTAssertEqual(hub.search.focus, start + 1)
        XCTAssertNil(model.takeSearchKey(ActionKey(name: "l"), editing: .search))
        XCTAssertEqual(hub.search.focus, start + 1)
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
        let pages = [["openspot:account"], ["openspot:general", "openspot:look", "openspot:notifications", "openspot:keyboard", "openspot:context-menu"], ["openspot:access", "openspot:agents", "openspot:channels"], ["openspot:developer"]]

        XCTAssertEqual(hub.groups.map { $0.items.map(\.id) }, pages)
        XCTAssertEqual(hub.groups.map(\.title), ["", "", "", ""])
        XCTAssertEqual(Array(hub.items.map(\.title)), ["Sign In", "General", "Appearance", "Notifications", "Keyboard", "Context Menu", "Permissions", "Agents & Terminal", "Channels", "Servers"])
        XCTAssertEqual(hub.items.first?.line, "Openspot Account")
        XCTAssertFalse(hub.own.contains { $0.id == "openspot:account" })
        model.show(grouping: .location)
        XCTAssertEqual(hub.groups.map { $0.items.map(\.id) }, pages)
    }

    func testEachOfOpenspotsSettingsIsItsOwnRowWithItsOwnPage() async throws {
        try await openHub()
        model.show(tab: .settings)

        model.pick("openspot:keyboard")

        XCTAssertEqual(model.openPage, .top(.keyboard))
        model.pick("openspot:access")
        XCTAssertEqual(model.openPage, .access)
        model.pick("openspot:general")
        XCTAssertEqual(model.openPage, .general)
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

    func testTheAccountIsARowOfTheList() async throws {
        try await openHub()
        model.show(tab: .settings)

        model.pick("openspot:account")

        XCTAssertEqual(hub.selection.picked, "openspot:account")
        XCTAssertEqual(model.openPage, .account)
    }

    func testCommandCommaSelectsGeneral() async throws {
        await model.reload()

        XCTAssertTrue(model.openSettings())

        XCTAssertTrue(model.isHubOpen)
        XCTAssertEqual(hub.selection.picked, "openspot:general")
        XCTAssertEqual(model.openPage, .general)
    }

    func testCommandCommaOnACardOpensManageAtItsRowAtSettings() async throws {
        try script("alpha", toml: "title = 'Alpha'", "printf 'item=a\\ntitle=A\\n'")
        try script("beta", toml: "title = 'Beta'", "printf 'item=b\\ntitle=B\\n'")
        await openPanel()
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "beta" }))

        XCTAssertTrue(model.handleKey(ActionKey(name: ",", isCommand: true)))

        XCTAssertTrue(model.isHubOpen)
        XCTAssertEqual(hub.selection.picked, "beta")
        XCTAssertEqual(model.openPage, .spotOf("beta"))
    }

    func testRemoveFromPanelMovesTheRowOffThePanelAndAddToPanelBringsItBack() async throws {
        try await openHub()
        model.pick("beta")
        XCTAssertEqual(hub.pickedItem?.place, .onPanel)

        model.setOnPanel(false, of: [try XCTUnwrap(hub.selection.picked)])

        XCTAssertEqual(hub.pickedItem?.place, .offPanel)
        XCTAssertFalse(model.visible.contains { $0.id == "beta" })
        model.setOnPanel(true, of: [try XCTUnwrap(hub.selection.picked)])
        XCTAssertEqual(hub.pickedItem?.place, .onPanel)
        XCTAssertTrue(model.visible.contains { $0.id == "beta" })
    }

    func testAPickInTheListSelectsItsCardOnTheOnePanelSelectionThatThePointerThenMoves() async throws {
        try await openHub()
        let alpha = try XCTUnwrap(model.placements.first { model.visible[$0.index].id == "alpha" })
        model.point(at: .panel(CGPoint(x: alpha.rect.midX, y: alpha.rect.midY)))

        model.pick("beta")

        XCTAssertEqual(model.selectedEntry?.id, "beta")
        model.point(at: .panel(CGPoint(x: alpha.rect.midX, y: alpha.rect.midY)))
        XCTAssertEqual(model.selectedEntry?.id, "alpha")
        XCTAssertEqual(hub.selection.picked, "beta")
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

        model.setOnPanel(false, of: [try XCTUnwrap(hub.selection.picked)])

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
        XCTAssertEqual(model.selection.card, model.panel.first(in: model.placements))
    }
}
