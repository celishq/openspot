import XCTest
@testable import OpenspotCore

@MainActor
final class ManageBookTests: PanelCase {
    private var manage: ManageBook {
        model.manage
    }

    private func arrange() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try script("beta", toml: "title = 'Beta'", "")
        await model.reload()
        model.arrange()
    }

    func testArrangeOpensManageWithTheFirstRowPicked() async throws {
        try await arrange()

        XCTAssertEqual(Array(manage.installed.map(\.id).prefix(2)), ["alpha", "beta"])
        XCTAssertEqual(manage.picked, "alpha")
        XCTAssertEqual(model.settingsBook.page, .spotOf("alpha"))
        XCTAssertFalse(manage.isEmpty)
    }

    func testAnEmptyChoiceLeavesNoRowPickedUntilTheNextPick() async throws {
        try await arrange()

        model.choose([])

        XCTAssertNil(manage.picked)
        XCTAssertNil(manage.pickedItem)
        XCTAssertEqual(manage.choice.count, 0)
        model.takeManageItems()
        XCTAssertNil(manage.picked)
        model.pick("beta")
        XCTAssertEqual(manage.picked, "beta")
    }

    func testTheOverviewListsWhatNeedsYouEachUpdateAndAFewStorePicksWithNoFullAccess() {
        let url = URL(fileURLWithPath: "/tmp")
        func item(_ id: String, kind: ManageItem.Kind? = nil) -> ManageItem {
            ManageItem(id: id, kind: kind ?? .spot(Spot(id: id, name: id, url: url)), title: id, line: "")
        }
        var waiting = item("waiting")
        waiting.needsYou = true
        var old = item("old")
        old.hasUpdate = true
        var wide = Spot(id: "wide", name: "Wide", url: url)
        wide.uses = [.fullAccess]
        var had = item("had", kind: .store(Spot(id: "had", name: "Had", url: url)))
        had.isInstalled = true
        let offered = ["one", "two", "three", "four"].map { item($0, kind: .store(Spot(id: $0, name: $0, url: url))) }

        let overview = ManageOverview(installed: [item("calm"), waiting, old], store: [had, item("wide", kind: .store(wide))] + offered)

        XCTAssertEqual(overview.needsYou.map(\.id), ["waiting"])
        XCTAssertEqual(overview.updates.map(\.id), ["old"])
        XCTAssertEqual(overview.picks.map(\.id), ["one", "two", "three"])
        XCTAssertTrue(ManageOverview(installed: [item("calm")], store: []).isEmpty)
    }

    func testAReopenShowsThePickItsAboutAndTheScrollItWasLeftAtAndAnOpenForASpotPicksIt() async throws {
        try await arrange()
        model.pick("beta")
        model.toggleAbout()
        manage.keep(listOffset: 120)

        model.endArranging(moving: false)
        model.arrange()

        XCTAssertEqual(manage.picked, "beta")
        XCTAssertTrue(manage.isAboutOpen)
        XCTAssertEqual(manage.listStart, .offset(120))
        model.endArranging(moving: false)
        model.openPage(ofSpot: "alpha")
        XCTAssertEqual(manage.picked, "alpha")
        XCTAssertEqual(manage.listStart, .row("alpha"))
    }

    func testATypedKeyGoesToTheSearchAndEscapeClearsTheSearchThenClosesTheWindow() async throws {
        try await arrange()
        let escape = ActionKey(name: "escape")

        XCTAssertEqual(manage.searchTurn(of: ActionKey(name: "a"), editing: .none), .focus)
        XCTAssertEqual(manage.searchTurn(of: ActionKey(name: "?"), editing: .none), .focus)
        XCTAssertNil(manage.searchTurn(of: ActionKey(name: "a"), editing: .text))
        XCTAssertNil(manage.searchTurn(of: ActionKey(name: " "), editing: .none))
        XCTAssertNil(manage.searchTurn(of: ActionKey(name: "f", isCommand: true), editing: .none))
        XCTAssertNil(manage.searchTurn(of: ActionKey(name: "down"), editing: .none))
        XCTAssertNil(manage.searchTurn(of: escape, editing: .text))
        model.searchManage("al")
        XCTAssertEqual(model.takeSearchKey(escape, editing: .none), .clear)
        XCTAssertEqual(manage.query, "")
        XCTAssertEqual(model.takeSearchKey(escape, editing: .none), .close)
        XCTAssertNil(model.arranging)
    }

    func testALetterTypedInTheSearchIsTypingWhileEscapeTheArrowsAndReturnKeepTheirTurns() async throws {
        try await arrange()

        XCTAssertNil(manage.searchTurn(of: ActionKey(name: "a"), editing: .search))
        XCTAssertNil(manage.searchTurn(of: ActionKey(name: "?"), editing: .search))
        XCTAssertEqual(manage.searchTurn(of: ActionKey(name: "escape"), editing: .search), .close)
        model.searchManage("al")
        XCTAssertEqual(manage.searchTurn(of: ActionKey(name: "down"), editing: .search), .follow)
        XCTAssertEqual(manage.searchTurn(of: ActionKey(name: "return"), editing: .search), .follow)
        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "escape"), editing: .search), .clear)
        XCTAssertEqual(manage.query, "")
    }

    func testALetterTypedOutsideTheSearchAsksTheSearchToTakeFocusAndALetterInsideAsksNothing() async throws {
        try await arrange()
        let start = manage.searchFocus

        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "a"), editing: .none), .focus)
        XCTAssertEqual(manage.searchFocus, start + 1)
        XCTAssertNil(model.takeSearchKey(ActionKey(name: "l"), editing: .search))
        XCTAssertEqual(manage.searchFocus, start + 1)
    }

    func testTheWindowTitleIsTheLibraryTheResultsOrTheOpenedSpotAndAPickTellsNoReaderOfIt() async throws {
        try await arrange()
        XCTAssertEqual(manage.title, "Library")
        nonisolated(unsafe) var told = 0
        withObservationTracking { _ = manage.title } onChange: { told += 1 }

        model.pick("beta")

        XCTAssertEqual(told, 0)
        model.searchManage("al")
        XCTAssertEqual(manage.title, "Results")
        model.searchManage("")
        model.openItem("beta")
        XCTAssertEqual(manage.title, "Beta")
        model.closeItem()
        XCTAssertEqual(manage.title, "Library")
    }

    func testTheAccountAndEachOfOpenspotsSettingsFollowEveryGroupAndFilter() async throws {
        try await arrange()
        let pinned = ["account", "openspot:general", "openspot:keyboard", "openspot:look", "openspot:access", "openspot:context-menu"]

        XCTAssertEqual(Array(manage.items.map(\.id).prefix(6)), pinned)
        XCTAssertEqual(Array(manage.items.map(\.title).prefix(6)), ["Account", "General", "Keyboard", "Appearance", "Privacy", "Context Menu"])
        XCTAssertFalse(manage.installed.contains { $0.id == "account" })
        model.show(grouping: .location)
        XCTAssertEqual(manage.groups.first?.items.map(\.id), pinned)
    }

    func testEachOfOpenspotsSettingsIsItsOwnRowWithItsOwnPage() async throws {
        try await arrange()

        model.pick("openspot:keyboard")

        XCTAssertEqual(model.settingsBook.page, .top(.keyboard))
        model.pick("openspot:access")
        XCTAssertEqual(model.settingsBook.page, .access)
        model.pick("openspot:general")
        XCTAssertEqual(model.settingsBook.page, .general)
    }

    func testASearchKeepsOnlyThePinnedRowsThatMatchIt() async throws {
        try await arrange()

        model.searchManage("keyboard")

        XCTAssertTrue(manage.items.contains { $0.id == "openspot:keyboard" })
        XCTAssertFalse(manage.items.contains { $0.id == "openspot:general" || $0.id == "account" })
        model.searchManage("")
        XCTAssertEqual(manage.items.first?.id, "account")
        XCTAssertTrue(manage.items.contains { $0.id == "openspot:context-menu" })
    }

    func testAClickPicksARowAndItsPageAndAPointerNeverDoes() async throws {
        try await arrange()

        model.pick("beta")

        XCTAssertEqual(manage.picked, "beta")
        XCTAssertEqual(manage.pickedItem?.title, "Beta")
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        model.toggleAbout()
        XCTAssertTrue(manage.isAboutOpen)
        model.pick("alpha")
        XCTAssertFalse(manage.isAboutOpen)
    }

    func testTheAccountIsARowOfTheList() async throws {
        try await arrange()

        model.openAccount()

        XCTAssertEqual(manage.picked, "account")
        XCTAssertEqual(model.settingsBook.page, .account)
    }

    func testCommandCommaSelectsGeneral() async throws {
        await model.reload()

        XCTAssertTrue(model.openSettings())

        XCTAssertEqual(model.arranging, .full)
        XCTAssertEqual(manage.picked, "openspot:general")
        XCTAssertEqual(model.settingsBook.page, .general)
    }

    func testCommandCommaOnACardOpensManageAtItsRowAtSettings() async throws {
        try script("alpha", toml: "title = 'Alpha'", "printf 'item=a\\ntitle=A\\n'")
        try script("beta", toml: "title = 'Beta'", "printf 'item=b\\ntitle=B\\n'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "beta" })

        XCTAssertTrue(model.handleKey(ActionKey(name: ",", isCommand: true)))

        XCTAssertEqual(model.arranging, .full)
        XCTAssertEqual(manage.picked, "beta")
        XCTAssertFalse(manage.isAboutOpen)
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
    }

    func testRemoveFromPanelMovesTheRowOffThePanelAndAddToPanelBringsItBack() async throws {
        try await arrange()
        model.pick("beta")
        XCTAssertEqual(manage.pickedItem?.isOnPanel, true)

        model.removePickedFromPanel()

        XCTAssertEqual(manage.pickedItem?.isOffPanel, true)
        XCTAssertFalse(model.visible.contains { $0.id == "beta" })
        model.addPickedToPanel()
        XCTAssertEqual(manage.pickedItem?.isOnPanel, true)
        XCTAssertTrue(model.visible.contains { $0.id == "beta" })
    }

    func testManageKeepsItsOpenedPageWhenArrangeEnds() async throws {
        try await arrange()
        model.openItem("beta")

        model.endArranging(moving: false)

        XCTAssertFalse(model.settingsBook.isOpen)
        model.arrange()
        XCTAssertEqual(manage.opened, "beta")
        XCTAssertEqual(manage.picked, "beta")
    }

    func testAPickInTheListSelectsItsCardOnTheOnePanelSelectionThatThePointerThenMoves() async throws {
        try await arrange()
        let alpha = try XCTUnwrap(model.placements.first { model.visible[$0.index].id == "alpha" })
        model.point(at: .panel(CGPoint(x: alpha.rect.midX, y: alpha.rect.midY)))

        model.pick("beta")

        XCTAssertEqual(model.visible[model.selected].id, "beta")
        model.point(at: .panel(CGPoint(x: alpha.rect.midX, y: alpha.rect.midY)))
        XCTAssertEqual(model.visible[model.selected].id, "alpha")
        XCTAssertEqual(manage.picked, "beta")
    }

    func testNewSpotLeavesTheLibraryForTheFormThatMakesASpot() async throws {
        try "#!/bin/sh\nprintf 'text=t\\nvalue=Describe it\\n'\n".writeScript(to: core.appendingPathComponent("openspot.spot/new.sh"), toml: "title = 'New spot'\nplaces = []\n\n\(TestSpot.sheet)")
        try await arrange()

        model.openNewSpot()

        try await wait("the form of New spot") { self.model.openSheetID == "openspot/new" }
        XCTAssertNil(model.arranging)
    }

    func testAPickOffThePanelLeavesNoCardSelectedUntilThePointerSelectsOne() async throws {
        try await arrange()
        model.pick("beta")
        XCTAssertEqual(model.visible[model.selected].id, "beta")

        model.removePickedFromPanel()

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
        XCTAssertEqual(model.selected, model.firstCard)
    }
}
