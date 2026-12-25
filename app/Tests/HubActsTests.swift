import XCTest
@testable import OpenspotCore

@MainActor
final class HubActsTests: PanelCase {
    private let down = ActionKey(name: "down")
    private let space = ActionKey(name: " ")

    override var trash: @Sendable (URL) throws -> Void {
        let trash = folder.appendingPathComponent("trash", isDirectory: true)
        return { url in
            try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(url.lastPathComponent))
        }
    }

    private var offPanel: [String] {
        hub.installed.filter { $0.place == .offPanel }.map(\.id)
    }

    private func keep(row id: String, at rect: CGRect) {
        let ids = hub.outline.ids
        hub.keep(listRows: HubListRows(count: { ids.count }, index: { rect.contains($0) ? ids.firstIndex(of: id) : nil }, frame: { ids[$0] == id ? rect : nil }))
    }

    private func arrange(offPanel: [String] = []) async throws {
        for name in ["alpha", "beta", "gamma"] {
            try script(name, toml: "title = '\(name.capitalized)'", "")
        }
        for name in offPanel {
            _ = try model.files.config.change { $0.arrangement.set(isOnPanel: false, of: name) }
        }
        await model.reload()
        model.openHub()
    }

    func testASpotThatShipsOffIsListedMarkedOffAndTurningItOnRunsIt() async throws {
        try script("quiet", toml: "title = 'Quiet'\nenabled = false", "")
        try await arrange()

        let off = try XCTUnwrap(hub.installed.first { $0.id == "quiet" })
        XCTAssertEqual(off.mark, .off)
        XCTAssertNil(off.place?.note)
        XCTAssertEqual(hub.groups.map(\.title), ["On the Panel", "Turned Off"])
        XCTAssertEqual(hub.groups.last?.items.map(\.id), ["quiet"])
        XCTAssertNil(model.runsByID["quiet"])
        takeCalls()
        model.settingsBook.refresh()
        try await wait("its Use row") { self.model.settingsBook.rows.rows(of: "quiet").contains { $0.key == "enabled" } }
        let api = try XCTUnwrap(model.runs.api)
        _ = await api.work(for: CommandRequest.test(["setting", "set", "--spot", "quiet", "enabled", "true"], in: model.files.environment))?()
        try await wait("the spot runs") { self.model.runsByID["quiet"] != nil }
        try await wait("its mark goes") { self.hub.installed.first { $0.id == "quiet" }?.mark != .off }
    }

    func testCommandClickAddsARowShiftClickPicksARangeAndAClickPicksOne() async throws {
        try await arrange()

        model.togglePick("gamma")

        XCTAssertEqual(hub.selection.marked, ["alpha", "gamma"])
        XCTAssertEqual(hub.selection.picked, "gamma")
        XCTAssertEqual(hub.selection.choice.count, 2)
        model.extendPick(to: "alpha")
        XCTAssertEqual(hub.selection.marked, ["alpha", "beta", "gamma"])
        XCTAssertEqual(hub.selection.picked, "alpha")
        model.togglePick("beta")
        XCTAssertEqual(hub.selection.marked, ["alpha", "gamma"])
        model.pick("beta")
        XCTAssertEqual(hub.selection.marked, [])
        XCTAssertEqual(hub.selection.chosen, ["beta"])
        XCTAssertEqual(hub.selection.choice.count, 1)
    }

    func testTheListsSelectionPicksTheRowItAddsAndMarksEachChosenRowInListOrder() async throws {
        try await arrange()

        model.choose(["gamma", "alpha"])

        XCTAssertEqual(hub.selection.marked, ["alpha", "gamma"])
        XCTAssertEqual(hub.selection.picked, "gamma")
        XCTAssertEqual(hub.selection.chosen, ["alpha", "gamma"])
        model.choose(["beta"])
        XCTAssertEqual(hub.selection.marked, [])
        XCTAssertEqual(hub.selection.picked, "beta")
        XCTAssertEqual(model.openPage, .spotOf("beta"))
        model.choose([])
        XCTAssertEqual(hub.selection.chosen, [])
    }

    func testManyPickedSpotsLeaveAndJoinThePanelAtOnce() async throws {
        try await arrange()
        model.togglePick("beta")

        XCTAssertTrue(hub.selection.choice.removes)
        XCTAssertFalse(hub.selection.choice.adds)
        XCTAssertTrue(hub.selection.choice.trashes)
        model.setOnPanel(false)

        XCTAssertEqual(offPanel, ["alpha", "beta"])
        XCTAssertTrue(hub.selection.choice.adds)
        model.setOnPanel(true)
        XCTAssertEqual(offPanel, [])
    }

    func testMoveToTrashTakesEachPickedSpotThatYouCanRemove() async throws {
        try await arrange()
        model.togglePick("beta")

        model.trashChosen()

        XCTAssertFalse(model.hasSpot("alpha"))
        XCTAssertFalse(model.hasSpot("beta"))
    }

    func testCommandOneToThreeShowTheTabsInTheirOrderAlsoWhileYouType() async throws {
        try await arrange()

        for editing in [HubEditing.none, .search, .text] {
            for (index, tab) in HubTab.allCases.enumerated() {
                XCTAssertTrue(model.handleKey(ActionKey(name: "\(index + 1)", isCommand: true), editing: editing))
                XCTAssertEqual(hub.tab, tab)
            }
        }
    }

    func testCommandDeleteMovesThePickedSpotToTheTrash() async throws {
        try await arrange()
        model.pick("beta")

        XCTAssertTrue(model.handleKey(ActionKey(name: "backspace", isCommand: true)))

        XCTAssertFalse(model.hasSpot("beta"))
    }

    func testCommandWInTheHubIsLeftToItsWindowAlsoWhileThePanelIsRaisedOverIt() async throws {
        try await arrange()
        let close = ActionKey(name: "w", isCommand: true)

        XCTAssertFalse(model.handleKey(close, editing: .none))
        model.raisePanel()
        XCTAssertFalse(model.handleKey(close, editing: .none))
    }

    func testASpotThatComesWithOpenspotStaysWhenTheChoiceMovesTheRestToTheTrash() async throws {
        try "#!/bin/sh\necho\n".writeScript(to: core.spotFile("cups"), toml: "title = 'Cups'")
        try await arrange()
        _ = try XCTUnwrap(hub.installed.first { $0.id == "cups" })

        model.pick("cups")
        XCTAssertFalse(hub.selection.choice.trashes)
        model.togglePick("alpha")

        XCTAssertEqual(hub.selection.choice.count, 2)
        XCTAssertTrue(hub.selection.choice.trashes)
        model.trashChosen()
        XCTAssertFalse(model.hasSpot("alpha"))
        XCTAssertTrue(model.hasSpot("cups"))
    }

    func testEachActionOfManyPickedSpotsAppliesWhenItFitsAtLeastOne() {
        let url = URL(fileURLWithPath: "/tmp")
        func item(_ id: String) -> HubListItem {
            HubListItem(id: id, kind: .spot(HubOwnSpot(Spot(id: id, name: id, url: url))), title: id, line: "")
        }
        var old = item("old")
        old.own?.standing.hasUpdate = true
        old.own?.standing.place = .onPanel
        var off = item("off")
        off.own?.standing.place = .offPanel
        off.own?.canRemove = true

        let choice = HubChoice([old, off, item("plain")])

        XCTAssertEqual(choice.count, 3)
        XCTAssertTrue(choice.adds)
        XCTAssertTrue(choice.removes)
        XCTAssertTrue(choice.updates)
        XCTAssertTrue(choice.trashes)
        XCTAssertEqual(HubChoice([item("plain"), item("calm")]), HubChoice([item("plain"), item("calm")]))
        XCTAssertFalse(HubChoice([item("plain"), item("calm")]).updates)
        XCTAssertFalse(HubChoice([item("plain"), item("calm")]).trashes)
    }

    func testARightClickOnARowOpensTheMenuOfItsCardGrownFromTheRow() async throws {
        try await arrange()
        let row = CGRect(x: 600, y: 200, width: 260, height: 44)
        keep(row: "beta", at: row)

        model.openRowMenu(at: CGPoint(x: row.midX, y: row.midY))

        XCTAssertEqual(hub.selection.picked, "beta")
        XCTAssertEqual(model.menuTarget?.entry.id, "beta")
        XCTAssertNil(model.menuTarget?.item)
        XCTAssertEqual(model.menuCard, row)
    }

    func testARightClickOnACardInThePaneOpensItsMenuUnderTheCardAtEachZoom() async throws {
        try await arrange()
        hub.pane.keep(bounds: CGRect(x: 0, y: 0, width: 1400, height: 900))
        let placement = try XCTUnwrap(model.placements.first { model.visible[$0.index].id == "beta" })
        let origin = model.panelOrigin(scrollOffset: model.panelScroll)
        let card = placement.rect.offsetBy(dx: origin.x, dy: origin.y)
        let shown = CGRect(x: card.minX * hub.pane.scale, y: card.minY * hub.pane.scale, width: card.width * hub.pane.scale, height: card.height * hub.pane.scale)

        model.openRowMenu(at: CGPoint(x: shown.midX, y: shown.midY))

        XCTAssertEqual(model.menuTarget?.entry.id, "beta")
        XCTAssertEqual(model.menuCard, shown)
        XCTAssertEqual(model.selection.card, placement.index)
        let frame = model.restingFrame(of: try XCTUnwrap(model.menu), item: shown, bounds: .zero)
        XCTAssertFalse(frame.rect.intersects(shown))
    }

    func testARightClickBesideTheRowsAndTheCardsOpensNoMenu() async throws {
        try await arrange()

        model.openRowMenu(at: CGPoint(x: -500, y: -500))

        XCTAssertNil(model.menu)
    }

    func testARightClickOpensTheMenuAtThePointerUnderItsRow() async throws {
        try await arrange()
        let row = CGRect(x: 10, y: 200, width: 260, height: 44)
        keep(row: "beta", at: row)
        hub.pane.keep(bounds: CGRect(x: 0, y: 0, width: 1400, height: 900))
        let pointer = CGPoint(x: 120, y: row.midY)

        model.openRowMenu(at: pointer)

        let menu = try XCTUnwrap(model.menu)
        let frame = model.restingFrame(of: menu, item: try XCTUnwrap(model.menuCard), bounds: .zero)
        XCTAssertEqual(frame.rect.minX, pointer.x)
        XCTAssertEqual(frame.rect.minY, row.maxY + SpotTokens.placeGap)
        XCTAssertFalse(frame.rect.intersects(row))
    }

    func testARightClickOnARowLowInTheWindowOpensTheMenuOverTheRow() async throws {
        try await arrange()
        let row = CGRect(x: 10, y: 820, width: 260, height: 44)
        keep(row: "beta", at: row)
        hub.pane.keep(bounds: CGRect(x: 0, y: 0, width: 1400, height: 900))

        model.openRowMenu(at: CGPoint(x: 120, y: row.midY))

        let menu = try XCTUnwrap(model.menu)
        let frame = model.restingFrame(of: menu, item: try XCTUnwrap(model.menuCard), bounds: .zero)
        XCTAssertEqual(frame.rect.maxY, row.minY - SpotTokens.placeGap)
        XCTAssertEqual(frame.stillEdge, .bottom)
    }

    func testTheActionsButtonOpensTheMenuUnderItsToolbarAtTheClickWithinTheWindow() async throws {
        try await arrange()
        keep(row: "beta", at: CGRect(x: 10, y: 200, width: 260, height: 44))
        hub.pane.keep(panelCorner: CGPoint(x: 990, y: 130))
        hub.pane.keep(bounds: CGRect(x: 0, y: 0, width: 1400, height: 900))
        model.pick("beta")
        let click = CGPoint(x: 1380 - 900, y: 26 - 40)

        model.showPageMenu(at: click)

        let menu = try XCTUnwrap(model.menu)
        let frame = model.restingFrame(of: menu, item: try XCTUnwrap(model.menuCard), bounds: .zero)
        XCTAssertEqual(frame.rect.minY, SpotTokens.hubToolbar - 40 + SpotTokens.placeGap)
        XCTAssertEqual(frame.rect.maxX, click.x)
        XCTAssertTrue(try XCTUnwrap(hub.pane.bounds).contains(frame.rect))
    }

    func testTypingInTheHubsMenuOfASpotFindsShowInStoreAndResetToDefaultsWhichTheCardsMenuOnThePanelLacks() async throws {
        try await arrange()
        keep(row: "beta", at: CGRect(x: 10, y: 200, width: 260, height: 44))
        hub.pane.keep(bounds: CGRect(x: 0, y: 0, width: 1400, height: 900))
        model.pick("beta")

        model.showPageMenu(at: CGPoint(x: 100, y: -10))

        let found = { (words: String, menu: ActionMenu?) -> [String] in
            var menu = menu
            menu?.search(words)
            return menu?.shown.map(\.title) ?? []
        }
        XCTAssertEqual(found("show in store", model.menu), ["Show in Store"])
        XCTAssertEqual(found("reset to defaults", model.menu), ["Reset to Defaults"])
        XCTAssertFalse(try XCTUnwrap(model.menu).rows.map(\.title).contains("Reset to Defaults"))
        let entry = try XCTUnwrap(model.entries.first { $0.id == "beta" })
        model.closeMenu()
        model.closeHub(givesPanel: true)
        let card = try XCTUnwrap(model.actionMenu(on: SpotsModel.Target(entry: entry, item: nil)))
        XCTAssertEqual(found("reset to defaults", card), [])
    }

    func testCommandKAfterARightClickOpensTheMenuFromTheRowAgain() async throws {
        try await arrange()
        let row = CGRect(x: 10, y: 200, width: 260, height: 44)
        keep(row: "beta", at: row)
        hub.pane.keep(bounds: CGRect(x: 0, y: 0, width: 1400, height: 900))
        model.openRowMenu(at: CGPoint(x: 120, y: row.midY))
        model.closeMenu()

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        let menu = try XCTUnwrap(model.menu)
        let frame = model.restingFrame(of: menu, item: try XCTUnwrap(model.menuCard), bounds: .zero)
        XCTAssertEqual(frame.rect.minX, row.minX)
    }

    func testARowKeptInTheWindowMeetsAPointOnThePanelWhereverThePanelLies() async throws {
        try await arrange()
        let row = CGRect(x: 600, y: 200, width: 260, height: 44)
        keep(row: "beta", at: row)
        hub.pane.keep(panelCorner: CGPoint(x: 990, y: 50))

        model.openRowMenu(at: CGPoint(x: row.midX - 900, y: row.midY + 40))

        XCTAssertEqual(model.menuTarget?.entry.id, "beta")
        XCTAssertEqual(model.menuCard, row.offsetBy(dx: -900, dy: 40))
    }

    func testCommandKWithTheListFocusedOpensTheMenuOfThePickedRow() async throws {
        try await arrange()
        let row = CGRect(x: 600, y: 250, width: 260, height: 44)
        keep(row: "beta", at: row)
        model.pick("beta")

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        XCTAssertEqual(model.menuTarget?.entry.id, "beta")
        XCTAssertEqual(model.menuCard, row)
    }

    func testArrowsMoveThePickOnlyWhileTheListHasFocus() async throws {
        try await arrange()
        model.pick("alpha")

        XCTAssertTrue(model.handleKey(down))
        XCTAssertEqual(hub.selection.picked, "beta")
        model.tap("alpha")
        XCTAssertEqual(hub.selection.picked, "alpha")
        _ = model.handleKey(down)
        XCTAssertEqual(hub.selection.picked, "alpha")
    }

    func testSpaceTakesThePickedSpotOffThePanelAndPutsItBack() async throws {
        try await arrange()
        model.pick("beta")

        XCTAssertTrue(model.handleKey(space))
        XCTAssertEqual(offPanel, ["beta"])
        XCTAssertTrue(model.handleKey(space))
        XCTAssertEqual(offPanel, [])
    }

    func testThePickedSpotSaysWhetherItIsOnThePanel() async throws {
        try await arrange()
        model.pick("beta")

        XCTAssertEqual(hub.pickedItem?.place, .onPanel)
        model.setOnPanel(false, of: ["beta"])
        XCTAssertEqual(offPanel, ["beta"])
        XCTAssertEqual(hub.pickedItem?.place, .offPanel)
        model.setOnPanel(true, of: ["beta"])
        XCTAssertEqual(offPanel, [])
        model.show(tab: .settings)
        model.pick(SpotsModel.item(of: .general))
        XCTAssertNil(hub.pickedItem?.place)
    }

    func testPointingAtACardSelectsItAsThePanelDoesAndLeavesThePickAndItsPage() async throws {
        try await arrange()
        let index = try XCTUnwrap(model.visible.firstIndex { $0.id == "beta" })
        let rect = try XCTUnwrap(model.placements.first { $0.index == index }).rect
        let page = model.openPage

        model.point(at: .panel(CGPoint(x: rect.midX, y: rect.midY)))

        XCTAssertEqual(model.selection.card, index)
        XCTAssertNil(model.drag)
        XCTAssertEqual(hub.selection.picked, "alpha")
        XCTAssertEqual(model.openPage, page)
    }

    func testEmptySlotsShowOnlyWhileThePointerIsOnThePanelOrACardIsCarried() async throws {
        try await arrange()
        model.dragRest = .zero
        XCTAssertFalse(model.showsSlots)

        model.point(at: .panel(CGPoint(x: 1, y: 1)))
        XCTAssertTrue(model.showsSlots)
        model.point(at: .panel(nil))
        XCTAssertFalse(model.showsSlots)
        model.dragSpot("beta", by: CGSize(width: 2, height: 0))
        XCTAssertTrue(model.showsSlots)
        model.cancelDrag()
        XCTAssertFalse(model.showsSlots)
    }

    private func typeInSearch(_ key: ActionKey) -> Bool {
        model.takeSearchKey(key, editing: .search) != nil || model.handleKey(key, editing: .search)
    }

    func testKeysTypedWhileTheSearchEditsChangeNothing() async throws {
        try await arrange()
        model.pick("beta")
        let selected = model.selection.card
        let placements = model.placements
        let onPanel = hub.installed.map(\.place)
        let keys = [space, ActionKey(name: "backspace", isCommand: true), down, ActionKey(name: "up"), ActionKey(name: "left"), ActionKey(name: "right"), ActionKey(name: "left", isShift: true), ActionKey(name: "down", isShift: true)]

        let taken = keys.filter(typeInSearch).map(\.name)

        XCTAssertEqual(taken, [])
        XCTAssertEqual(hub.selection.picked, "beta")
        XCTAssertEqual(model.selection.card, selected)
        XCTAssertEqual(model.placements, placements)
        XCTAssertEqual(hub.installed.map(\.place), onPanel)
        XCTAssertNotNil(model.entry("beta"))
    }

    func testALetterWithTheListHiddenAsksTheSearchForNoFocus() async throws {
        try await arrange()

        model.showList(false)

        XCTAssertNil(model.takeSearchKey(ActionKey(name: "a"), editing: .none))
    }

    func testFindAsksTheSearchForFocus() async throws {
        try await arrange()
        let focus = model.hub.search.focus

        model.findInHub()

        XCTAssertEqual(model.hub.search.focus, focus + 1)
    }
}
