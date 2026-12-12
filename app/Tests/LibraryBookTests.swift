import XCTest
@testable import OpenspotCore

@MainActor
final class LibraryBookTests: PanelCase {
    private var library: LibraryBook {
        model.library
    }

    private func arrange() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try script("beta", toml: "title = 'Beta'", "")
        await model.reload()
        model.arrange()
    }

    func testArrangeOpensManageWithTheFirstRowPicked() async throws {
        try await arrange()

        XCTAssertEqual(Array(library.installed.map(\.id).prefix(2)), ["alpha", "beta"])
        XCTAssertEqual(library.picked, "alpha")
        XCTAssertEqual(model.settingsBook.page, .spotOf("alpha"))
        XCTAssertFalse(library.isEmpty)
    }

    func testAnEmptyChoiceLeavesNoRowPickedUntilTheNextPick() async throws {
        try await arrange()

        model.choose([])

        XCTAssertNil(library.picked)
        XCTAssertNil(library.pickedItem)
        XCTAssertEqual(library.choice.count, 0)
        model.takeLibraryItems()
        XCTAssertNil(library.picked)
        model.pick("beta")
        XCTAssertEqual(library.picked, "beta")
    }

    func testTheOverviewListsWhatNeedsYouEachUpdateAndAFewStorePicksWithNoFullAccess() {
        let url = URL(fileURLWithPath: "/tmp")
        func item(_ id: String, kind: LibraryListItem.Kind? = nil) -> LibraryListItem {
            LibraryListItem(id: id, kind: kind ?? .spot(Spot(id: id, name: id, url: url)), title: id, line: "")
        }
        var waiting = item("waiting")
        waiting.needsYou = true
        var old = item("old")
        old.standing.hasUpdate = true
        var wide = Spot(id: "wide", name: "Wide", url: url)
        wide.uses = [.fullAccess]
        var had = item("had", kind: .store(Spot(id: "had", name: "Had", url: url)))
        had.isInstalled = true
        let offered = ["one", "two", "three", "four"].map { item($0, kind: .store(Spot(id: $0, name: $0, url: url))) }

        let overview = LibraryOverview(installed: [item("calm"), waiting, old], store: [had, item("wide", kind: .store(wide))] + offered)

        XCTAssertEqual(overview.needsYou.map(\.id), ["waiting"])
        XCTAssertEqual(overview.updates.map(\.id), ["old"])
        XCTAssertEqual(overview.picks.map(\.id), ["one", "two", "three"])
        XCTAssertTrue(LibraryOverview(installed: [item("calm")], store: []).isEmpty)
    }

    func testAReopenShowsThePickAndTheScrollItWasLeftAtAndAnOpenForASpotPicksIt() async throws {
        try await arrange()
        model.pick("beta")
        library.keep(listOffset: 120)

        model.endArranging(moving: false)
        model.arrange()

        XCTAssertEqual(library.picked, "beta")
        XCTAssertEqual(library.listStart, .offset(120))
        model.endArranging(moving: false)
        model.openPage(ofSpot: "alpha")
        XCTAssertEqual(library.picked, "alpha")
        XCTAssertEqual(library.listStart, .row("alpha"))
    }

    func testAReopenOfAListLeftAtItsTopStartsAtTheTopNotAtAnOffset() async throws {
        try await arrange()
        library.keep(listOffset: 0)

        model.endArranging(moving: false)
        model.arrange()

        XCTAssertEqual(library.listStart, .top)
        library.keep(listOffset: -12)
        model.endArranging(moving: false)
        model.arrange()
        XCTAssertEqual(library.listStart, .top)
    }

    func testATypedKeyGoesToTheSearchAndEscapeClearsTheSearchThenClosesTheWindow() async throws {
        try await arrange()
        let escape = ActionKey(name: "escape")

        XCTAssertEqual(library.searchTurn(of: ActionKey(name: "a"), editing: .none), .focus)
        XCTAssertEqual(library.searchTurn(of: ActionKey(name: "?"), editing: .none), .focus)
        XCTAssertNil(library.searchTurn(of: ActionKey(name: "a"), editing: .text))
        XCTAssertNil(library.searchTurn(of: ActionKey(name: " "), editing: .none))
        XCTAssertNil(library.searchTurn(of: ActionKey(name: "f", isCommand: true), editing: .none))
        XCTAssertNil(library.searchTurn(of: ActionKey(name: "down"), editing: .none))
        XCTAssertNil(library.searchTurn(of: escape, editing: .text))
        model.searchLibrary("al")
        XCTAssertEqual(model.takeSearchKey(escape, editing: .none), .clear)
        XCTAssertEqual(library.query, "")
        XCTAssertEqual(model.takeSearchKey(escape, editing: .none), .close)
        XCTAssertNil(model.arranging)
    }

    func testALetterTypedInTheSearchIsTypingWhileEscapeTheArrowsAndReturnKeepTheirTurns() async throws {
        try await arrange()

        XCTAssertNil(library.searchTurn(of: ActionKey(name: "a"), editing: .search))
        XCTAssertNil(library.searchTurn(of: ActionKey(name: "?"), editing: .search))
        XCTAssertEqual(library.searchTurn(of: ActionKey(name: "escape"), editing: .search), .close)
        model.searchLibrary("al")
        XCTAssertEqual(library.searchTurn(of: ActionKey(name: "down"), editing: .search), .follow)
        XCTAssertEqual(library.searchTurn(of: ActionKey(name: "return"), editing: .search), .follow)
        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "escape"), editing: .search), .clear)
        XCTAssertEqual(library.query, "")
    }

    func testALetterTypedOutsideTheSearchAsksTheSearchToTakeFocusAndALetterInsideAsksNothing() async throws {
        try await arrange()
        let start = library.searchFocus

        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "a"), editing: .none), .focus)
        XCTAssertEqual(library.searchFocus, start + 1)
        XCTAssertNil(model.takeSearchKey(ActionKey(name: "l"), editing: .search))
        XCTAssertEqual(library.searchFocus, start + 1)
    }

    func testTheWindowTitleIsTheLibraryTheResultsOrTheOpenedSpotAndAPickTellsNoReaderOfIt() async throws {
        try await arrange()
        XCTAssertEqual(library.title, "Library")
        nonisolated(unsafe) var told = 0
        withObservationTracking { _ = library.title } onChange: { told += 1 }

        model.pick("beta")

        XCTAssertEqual(told, 0)
        model.searchLibrary("al")
        XCTAssertEqual(library.title, "Results")
        model.searchLibrary("")
        XCTAssertEqual(library.title, "Library")
    }

    func testTheAccountAndEachOfOpenspotsSettingsFollowEveryGroupAndFilter() async throws {
        try await arrange()
        let pinned = ["account", "openspot:general", "openspot:keyboard", "openspot:look", "openspot:access", "openspot:context-menu"]

        XCTAssertEqual(Array(library.items.map(\.id).prefix(6)), pinned)
        XCTAssertEqual(Array(library.items.map(\.title).prefix(6)), ["Account", "General", "Keyboard", "Appearance", "Privacy", "Context Menu"])
        XCTAssertFalse(library.installed.contains { $0.id == "account" })
        model.show(grouping: .location)
        XCTAssertEqual(library.groups.first?.items.map(\.id), pinned)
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

        model.searchLibrary("keyboard")

        XCTAssertTrue(library.items.contains { $0.id == "openspot:keyboard" })
        XCTAssertFalse(library.items.contains { $0.id == "openspot:general" || $0.id == "account" })
        model.searchLibrary("")
        XCTAssertEqual(library.items.first?.id, "account")
        XCTAssertTrue(library.items.contains { $0.id == "openspot:context-menu" })
    }

    func testTheShownTitleIsThePickedItems() async throws {
        try await arrange()

        model.pick("beta")
        XCTAssertEqual(library.shownTitle, "Beta")
        model.pick("alpha")
        XCTAssertEqual(library.shownTitle, "Alpha")
    }

    func testAClickPicksARowAndItsPageAndAPointerNeverDoes() async throws {
        try await arrange()

        model.pick("beta")

        XCTAssertEqual(library.picked, "beta")
        XCTAssertEqual(library.pickedItem?.title, "Beta")
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        model.pick("alpha")
        XCTAssertEqual(model.settingsBook.page, .spotOf("alpha"))
    }

    func testTheAccountIsARowOfTheList() async throws {
        try await arrange()

        model.pick("account")

        XCTAssertEqual(library.picked, "account")
        XCTAssertEqual(model.settingsBook.page, .account)
    }

    func testCommandCommaSelectsGeneral() async throws {
        await model.reload()

        XCTAssertTrue(model.openSettings())

        XCTAssertEqual(model.arranging, .library)
        XCTAssertEqual(library.picked, "openspot:general")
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

        XCTAssertEqual(model.arranging, .library)
        XCTAssertEqual(library.picked, "beta")
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
    }

    func testRemoveFromPanelMovesTheRowOffThePanelAndAddToPanelBringsItBack() async throws {
        try await arrange()
        model.pick("beta")
        XCTAssertEqual(library.pickedItem?.panel, .on)

        model.setOnPanel(false, of: [try XCTUnwrap(library.picked)])

        XCTAssertEqual(library.pickedItem?.panel, .off)
        XCTAssertFalse(model.visible.contains { $0.id == "beta" })
        model.setOnPanel(true, of: [try XCTUnwrap(library.picked)])
        XCTAssertEqual(library.pickedItem?.panel, .on)
        XCTAssertTrue(model.visible.contains { $0.id == "beta" })
    }

    func testManageKeepsItsPickWhenArrangeEnds() async throws {
        try await arrange()
        model.pick("beta")

        model.endArranging(moving: false)

        XCTAssertFalse(model.settingsBook.isOpen)
        model.arrange()
        XCTAssertEqual(library.picked, "beta")
    }

    func testAPickInTheListSelectsItsCardOnTheOnePanelSelectionThatThePointerThenMoves() async throws {
        try await arrange()
        let alpha = try XCTUnwrap(model.placements.first { model.visible[$0.index].id == "alpha" })
        model.point(at: .panel(CGPoint(x: alpha.rect.midX, y: alpha.rect.midY)))

        model.pick("beta")

        XCTAssertEqual(model.visible[model.selected].id, "beta")
        model.point(at: .panel(CGPoint(x: alpha.rect.midX, y: alpha.rect.midY)))
        XCTAssertEqual(model.visible[model.selected].id, "alpha")
        XCTAssertEqual(library.picked, "beta")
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

        model.setOnPanel(false, of: [try XCTUnwrap(library.picked)])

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
