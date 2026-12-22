import XCTest
@testable import OpenspotCore

final class ActionMenuTests: XCTestCase {
    private let paste = CommandAction(id: "paste", title: "Paste", key: ActionKey(text: "cmd+return"))
    private let delete = CommandAction(id: "delete", title: "Delete", confirm: "Delete this?")
    private let new = CommandAction(id: "new", title: "New", scope: .spot)
    private let item = SpotItem(title: "One", run: "1")
    private let share = CommandAction(id: "share", title: "Share", key: ActionKey(text: "cmd+shift+c"), scope: .spot, after: .close)
    private let delete2 = CommandAction(id: "delete", title: "Delete", key: ActionKey(text: "cmd+backspace"), scope: .spot)

    private func app(_ actions: CommandAction...) -> [OfferedAction] {
        actions.map { OfferedAction(action: $0, owner: "openspot/actions") }
    }

    private func command(kind: SpotKind = .list, openTitle: String? = "Copy") -> Spot {
        Spot(id: "a/A", name: "A", url: URL(fileURLWithPath: "/bin/true"), kind: kind, openTitle: openTitle, frameActions: [paste, delete, new])
    }

    private func long() throws -> ActionMenu {
        let actions = ["Open in Zed", "Open in Cursor", "Use Zed by default", "Use Cursor by default", "Show in Finder"].enumerated().map {
            CommandAction(id: "a\($0.offset)", title: $0.element)
        } + [CommandAction(id: "copy", title: "Copy path", key: ActionKey(text: "cmd+shift+c"))]
        return try XCTUnwrap(ActionMenu(spot: Spot(id: "a", name: "A", url: URL(fileURLWithPath: "/bin/true"), kind: .list, openTitle: "Open", frameActions: actions), item: item))
    }

    func testARowGivesNoIconToAButtonOfItsMenu() throws {
        let row = try XCTUnwrap(Frame(text: "item=👋\ntitle=waving hand\nicon.paste=👋🏽\nicon.delete=trash\n").items.first)
        let menu = try XCTUnwrap(ActionMenu(spot: command(), item: row))
        let icon = { (title: String) in menu.rows.first { $0.title == title }?.icon }

        XCTAssertNil(icon("Paste"))
        XCTAssertNil(icon("Delete"))
        XCTAssertEqual(row.fields, [])
    }

    func testALongMenuOpensOnItsFirstRow() throws {
        XCTAssertEqual(try long().selectedRow?.title, "Open")
    }

    func testAMenuOfMoreThanFiveRowsFindsRowsByTheirWords() throws {
        var menu = try long()
        menu.move(by: 2)

        menu.search("zed")

        XCTAssertTrue(menu.isSearchable)
        XCTAssertEqual(menu.shown.map(\.title), ["Open in Zed", "Use Zed by default"])
        XCTAssertEqual(menu.lines, [.search, .row(0), .row(1)])
        XCTAssertEqual(menu.fullHeight, SpotTokens.menuHeight(rows: 8))
        XCTAssertEqual(menu.selectedRow?.title, "Open in Zed")
        menu.move(by: 1)
        XCTAssertEqual(menu.press()?.title, "Use Zed by default")
        menu.search("nothing")
        XCTAssertNil(menu.press())
        XCTAssertEqual(menu.miss, "No action matches “nothing”")
        XCTAssertEqual(menu.lines, [.search, .miss("No action matches “nothing”")])
    }

    func testTheKeyOfAnActionThatTheSearchHidesStillSelectsIt() throws {
        var menu = try long()
        menu.search("zed")

        menu.select(try XCTUnwrap(menu.rows.last?.action))

        XCTAssertEqual(menu.query, "")
        XCTAssertEqual(menu.selectedRow?.title, "Copy path")
    }

    func testAMenuOfThreeRowsSearchesAndAMenuOfTwoDoesNot() throws {
        let three = try XCTUnwrap(ActionMenu(spot: command(), item: item))
        let two = try XCTUnwrap(ActionMenu(
            spot: Spot(id: "b", name: "B", url: URL(fileURLWithPath: "/bin/true"), kind: .list, openTitle: "Copy", frameActions: [paste, delete]),
            item: item,
            showsOpen: false
        ))

        XCTAssertTrue(three.isSearchable)
        XCTAssertEqual(three.lines.count, three.rows.count + 1)
        XCTAssertEqual(two.rows.count, 2)
        XCTAssertFalse(two.isSearchable)
        XCTAssertEqual(two.lines, [.row(0), .row(1)])
    }

    func testEachRowOfAPanelCardsMenuActsOnThatCard() throws {
        let menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil, offered: app(share)))

        XCTAssertEqual(menu.rows.dropFirst().filter { $0.action == nil }.map(\.title), [])
        XCTAssertFalse(menu.rows.map(\.title).contains("Edit Spots"))
    }

    func testAnItemListsWhatEnterDoesThenEachAction() throws {
        let menu = try XCTUnwrap(ActionMenu(spot: command(), item: item))

        XCTAssertEqual(menu.rows.map(\.title), ["Copy", "Paste", "Delete", "New"])
        XCTAssertEqual(menu.rows.map(\.keyLabel), ["⏎", "⌘⏎", "", ""])
    }

    func testAnItemCanHideAnAction() throws {
        let menu = try XCTUnwrap(ActionMenu(spot: command(), item: SpotItem(title: "One", run: "1", hides: ["paste"])))

        XCTAssertEqual(menu.rows.map(\.title), ["Copy", "Delete", "New"])
    }

    func testAMenuThatOffersSharingEndsWithIt() throws {
        let menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil, offered: app(share, delete2)))

        XCTAssertEqual(menu.rows.map(\.title), ["Open", "New", "Share", "Delete"])
        XCTAssertEqual(menu.rows[2].action, share)
        XCTAssertEqual(menu.rows[2].owner, "openspot/actions")
    }

    func testAMenuWithOnlySharingStillOpens() throws {
        let slider = Spot(id: "a", name: "A", url: URL(fileURLWithPath: "/bin/true"), kind: .slider)

        XCTAssertNil(ActionMenu(spot: slider, item: nil))
        XCTAssertEqual(ActionMenu(spot: slider, item: nil, offered: app(share))?.rows.map(\.title), ["Share"])
    }

    func testTheRowsOfTheAppStayOutOfTheHint() throws {
        let plain = Spot(id: "a", name: "A", url: URL(fileURLWithPath: "/bin/true"), kind: .list)

        XCTAssertEqual(ActionMenu(spot: plain, item: nil, offered: app(share, delete2))?.hint, "⏎ Open   ⌘K Actions")
    }

    func testWithNoItemOnlyTheCommandsActionsShow() throws {
        let menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil))

        XCTAssertEqual(menu.rows.map(\.title), ["Open", "New"])
    }

    func testTheHintAlsoNamesAnActionThatHoldsEscape() throws {
        let cancel = CommandAction(id: "cancel", title: "Cancel", key: ActionKey(text: "escape"), scope: .spot)
        let trash = CommandAction(id: "remove", title: "Move to Trash", key: ActionKey(text: "cmd+return"), scope: .spot)
        let sheet = Spot(id: "apps", name: "Apps", url: URL(fileURLWithPath: "/bin/true"), kind: .list, frameActions: [cancel, trash])

        XCTAssertEqual(ActionMenu(spot: sheet, item: item)?.hint, "⏎ Open   ⌘⏎ Move to Trash   Esc Cancel")
    }

    func testAnOpenListWithNoSelectedItemLeavesOutOpen() throws {
        let menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil, showsOpen: false))

        XCTAssertEqual(menu.rows.map(\.title), ["New"])
    }

    func testTheHintNamesTheFirstKeysAndTheMenu() throws {
        let keyed = Spot(id: "a/A", name: "A", url: URL(fileURLWithPath: "/bin/true"), kind: .list, openTitle: "Copy", frameActions: [paste, delete, new])

        XCTAssertEqual(ActionMenu(spot: keyed, item: item)?.hint, "⏎ Copy   ⌘⏎ Paste   ⌘K Actions")
        XCTAssertEqual(ActionMenu(spot: keyed, item: nil, showsOpen: false)?.hint, "⌘K Actions")
    }

    func testEachKindOfSpotSaysWhatEnterDoes() {
        XCTAssertEqual(command(kind: .launch).openTitle(hasItem: false), "Open")
        XCTAssertEqual(command(kind: .toggle).openTitle(hasItem: false), "Toggle")
        XCTAssertEqual(command(kind: .list).openTitle(hasItem: false), "Open")
        XCTAssertNil(command(kind: .slider).openTitle(hasItem: false))
    }

    func testAMovePastAnEndGoesRoundAndAHeldKeyStops() throws {
        var menu = try XCTUnwrap(ActionMenu(spot: command(), item: item))

        menu.move(by: -1, isRepeat: true)
        XCTAssertEqual(menu.selected, 0)
        menu.move(by: -1)
        XCTAssertEqual(menu.selected, 3)
        menu.move(by: 1)
        XCTAssertEqual(menu.selected, 0)
        menu.move(by: 30)
        XCTAssertEqual(menu.selected, 3)
    }

    func testARunningRowSaysThatItsPressStopsTheCall() throws {
        let keyed = Spot(id: "a", name: "A", url: URL(fileURLWithPath: "/bin/true"), kind: .launch, frameActions: [
            CommandAction(id: "copy", title: "Copy", key: ActionKey(text: "cmd+c"), scope: .spot)
        ])
        let menu = try XCTUnwrap(ActionMenu(spot: keyed, item: nil))
        let primary = menu.rows[0]
        let copy = menu.rows[1]

        XCTAssertEqual(menu.title(of: primary), "Open")
        XCTAssertEqual(menu.title(of: primary, isRunning: true), "Stop")
        XCTAssertEqual(menu.title(of: copy, isRunning: true), "Stop Copy")
        XCTAssertEqual(menu.hint(stopping: { $0.action == nil }), "⏎ Stop   ⌘C Copy")
        XCTAssertEqual(menu.hint(stopping: { $0.action != nil }), "⏎ Open   ⌘C Stop Copy")
        XCTAssertEqual(menu.hint(stopping: { _ in false }), menu.hint)
    }

    func testAPressOfARunningRowStopsWithNoQuestion() throws {
        let asking = Spot(id: "a", name: "A", url: URL(fileURLWithPath: "/bin/true"), kind: .launch, frameActions: [
            CommandAction(id: "wipe", title: "Wipe", scope: .spot, confirm: "Wipe all?")
        ])
        var menu = try XCTUnwrap(ActionMenu(spot: asking, item: nil, showsOpen: false))

        XCTAssertEqual(menu.press()?.action?.id, "wipe")
        XCTAssertEqual(menu.title(of: menu.rows[0]), "Wipe")
        XCTAssertEqual(menu.title(of: menu.rows[0], isRunning: true), "Stop Wipe")
    }

    func testOpenspotsActionsComeFirstWithNoHeaderThenEachOwnersGroupAToZWithAHeaderEach() throws {
        let icon = CommandAction(id: "change", title: "Change Icon", scope: .spot)
        let star = CommandAction(id: "star", title: "Star", scope: .spot)
        let edit = CommandAction(id: "edit", title: "Edit", scope: .spot)
        let menu = try XCTUnwrap(ActionMenu(
            spot: command(),
            item: nil,
            offered: [OfferedAction(action: star, owner: "z/Zoo", section: .spot("Zoo")), OfferedAction(action: icon, owner: "i/Icon", section: .spot("Icon"))] + app(edit)
        ))

        XCTAssertEqual(menu.rows.map(\.title), ["Open", "New", "Edit", "Change Icon", "Star"])
        XCTAssertEqual(menu.rows.map(\.owner), [nil, nil, "openspot/actions", "i/Icon", "z/Zoo"])
        XCTAssertEqual(menu.lines.filter { $0 != .divider(above: 2) }, [.search, .row(0), .row(1), .row(2), .title("Icon", above: 3), .row(3), .title("Zoo", above: 4), .row(4)])
    }

    func testASearchDropsTheHeadersAndAMenuOfOneGroupHasNone() throws {
        let icon = CommandAction(id: "change", title: "Change Icon", scope: .spot)
        var menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil, offered: [OfferedAction(action: icon, owner: "i/Icon", section: .spot("Icon"))]))
        let bare = Spot(id: "b", name: "B", url: URL(fileURLWithPath: "/bin/true"))
        let alone = try XCTUnwrap(ActionMenu(spot: bare, item: nil, showsOpen: false, offered: [OfferedAction(action: icon, owner: "i/Icon", section: .spot("Icon"))]))

        menu.search("icon")

        XCTAssertEqual(menu.shown.map(\.title), ["Icon › Change Icon"])
        XCTAssertEqual(menu.lines, [.search, .row(0)])
        XCTAssertEqual(alone.rows.map(\.title), ["Change Icon"])
        XCTAssertEqual(alone.titles, [])
    }

    private func offer(_ id: String, _ title: String, of spot: String? = nil, section: MenuSection = .change, isSearchOnly: Bool = false, isDestructive: Bool = false) -> OfferedAction {
        OfferedAction(action: CommandAction(id: id, title: title, scope: .spot, isDestructive: isDestructive), owner: spot ?? "openspot/actions", section: spot.map(MenuSection.spot) ?? section, isSearchOnly: isSearchOnly)
    }

    func testACardsMenuGoesFromUseToChangeToOtherSpotsToAwayWithALineBetweenItsOwnGroups() throws {
        let menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil, extras: [.history, .hide], offered: [
            offer("delete", "Move to Trash", section: .away, isDestructive: true), offer("edit", "Edit"), offer("star", "Star", of: "Zoo"), offer("stop", "Stop", section: .use), offer("pull", "Open Pull Request", of: "GitHub"),
        ]))

        XCTAssertEqual(menu.rows.map(\.title), ["Open", "New", "Stop", "Timeline", "Edit", "Open Pull Request", "Star", "Hide from Search", "Move to Trash"])
        XCTAssertEqual(menu.titles, ["GitHub", "Zoo"])
        XCTAssertEqual(menu.dividers, [4, 7])
        XCTAssertEqual(menu.rows.filter(\.isDestructive).map(\.title), ["Move to Trash"])
        XCTAssertEqual(menu.height, SpotTokens.menuHeight(rows: 12) + 2 * SpotTokens.menuDividerRoom)
    }

    func testTheWholeMenuOfACardKeepsItsOrderAndSearchFindsEachRowItDoesNotList() throws {
        let own = (1...5).map { CommandAction(id: "own\($0)", title: "Own \($0)", scope: .spot) }
        let spot = Spot(id: "a", name: "A", url: URL(fileURLWithPath: "/bin/true"), kind: .list, frameActions: own)
        var menu = try XCTUnwrap(ActionMenu(spot: spot, item: nil, extras: [.history, .settings, .hide], offered: [
            offer("stop", "Stop", section: .use), offer("edit", "Edit"), offer("delete", "Move to Trash", section: .away),
            offer("icon", "Change Icon", isSearchOnly: true), offer("icon.draw", "Draw…", isSearchOnly: true), offer("star", "Star", of: "Zoo"), offer("pull", "Pull", of: "GitHub"), offer("rare", "Rare", of: "GitHub", isSearchOnly: true),
        ], searchOnly: [.showInStore, .reset]))

        XCTAssertEqual(menu.rows.map(\.title), ["Open", "Own 1", "Own 2", "Own 3", "Own 4", "Stop", "Timeline", "Settings", "Edit", "Pull", "Hide from Search", "Move to Trash"])
        for (text, title) in [("own 5", "Own 5"), ("draw", "Change Icon › Draw…"), ("star", "Zoo › Star"), ("rare", "GitHub › Rare"), ("reset", CommandAction.reset.title), ("show in store", CommandAction.showInStore.title)] {
            menu.search(text)
            XCTAssertEqual(menu.shown.first?.title, title)
        }
    }

    func testARareActionIsFoundByTypingAndListedNowhere() throws {
        var menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil, offered: [offer("icon", "Change Icon", isSearchOnly: true), offer("icon.draw", "Draw…", isSearchOnly: true), offer("edit", "Edit")]))

        XCTAssertEqual(menu.rows.map(\.title), ["Open", "New", "Edit"])
        menu.search("icon")
        XCTAssertEqual(menu.shown.map(\.title), ["Change Icon › Draw…"])
        XCTAssertEqual(menu.dividers, [])
    }

    func testACardListsFourOfItsCommandsAndThreeOfEachOtherSpotAndTypingFindsTheRest() throws {
        let own = (1...6).map { CommandAction(id: "own\($0)", title: "Own \($0)", key: $0 == 6 ? ActionKey(text: "cmd+6") : nil, scope: .spot) }
        let spot = Spot(id: "a", name: "A", url: URL(fileURLWithPath: "/bin/true"), kind: .list, frameActions: own)
        var menu = try XCTUnwrap(ActionMenu(spot: spot, item: nil, offered: (1...5).map { offer("z\($0)", "Act \($0)", of: "Zoo") }))

        XCTAssertEqual(menu.rows.map(\.title), ["Open", "Own 1", "Own 2", "Own 3", "Own 4", "Act 1", "Act 2", "Act 3"])
        XCTAssertEqual(menu.action(on: try XCTUnwrap(ActionKey(text: "cmd+6"))), own[5])
        menu.select(own[5])
        XCTAssertEqual(menu.selectedRow?.action, own[5])
        menu.search("act 5")
        XCTAssertEqual(menu.shown.map(\.title), ["Zoo › Act 5"])
        XCTAssertEqual(menu.selectedRow?.owner, "Zoo")
    }

    func testOtherSpotsFillOnlyTheRoomThatTheMenusOwnGroupsLeaveInThePanel() throws {
        let many = ["A", "B", "C", "D", "E", "F", "G", "H"].flatMap { (spot: String) in (1...3).map { offer("\(spot)\($0)", "\(spot) \($0)", of: spot) } }
        var menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil, offered: many + [offer("edit", "Edit"), offer("delete", "Move to Trash", section: .away)]))

        XCTAssertLessThanOrEqual(menu.fullHeight, ActionMenuFrame.bounds(under: SpotTokens.panelTop).height)
        XCTAssertEqual(menu.rows.map(\.title), ["Open", "New", "Edit", "A 1", "A 2", "A 3", "B 1", "B 2", "B 3", "Move to Trash"])
        menu.search("H 3")
        XCTAssertEqual(menu.shown.map(\.title), ["H › H 3"])
    }

    func testTwoSpotsOfOneNameKeepATitleEach() throws {
        let twins = ["b/Zoo", "a/Zoo"].map { OfferedAction(action: CommandAction(id: "star", title: $0, scope: .spot), owner: $0, section: .spot("Zoo")) }
        let menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil, offered: twins))

        XCTAssertEqual(menu.rows.suffix(2).map(\.title), ["a/Zoo", "b/Zoo"])
        XCTAssertEqual(menu.titles, ["Zoo", "Zoo"])
    }

    func testEachRowAndLineOfAGroupedMenuHasItsOwnPlace() throws {
        let menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil, offered: [offer("edit", "Edit"), offer("star", "Star", of: "Zoo"), offer("delete", "Move to Trash", section: .away)]))
        for y in [100, 700] as [CGFloat] {
            let frame = ActionMenuFrame(item: CGRect(x: 20, y: y, width: 60, height: 60), menu: menu, bounds: CGRect(x: 0, y: 80, width: 600, height: 700))
            let parts = frame.lines(of: menu).map(\.rect)

            XCTAssertEqual(menu.dividers.count, 2)
            for (above, below) in zip(parts, parts.dropFirst()) { XCTAssertLessThanOrEqual(above.maxY, below.minY) }
            XCTAssertEqual(try XCTUnwrap(parts.last).maxY, frame.rect(of: menu).maxY - SpotTokens.menuPadding)
            XCTAssertEqual(menu.shown.indices.map { frame.row(at: CGPoint(x: frame.rect.midX, y: frame.rowRect($0, of: menu).midY), of: menu) }, Array(menu.shown.indices))
        }
    }

    private func icon() -> [OfferedAction] {
        [("change", "Change Icon"), ("change.draw", "Draw…"), ("change.file", "Choose File…"), ("change.reset", "Reset Icon")].map {
            OfferedAction(action: CommandAction(id: $0.0, title: $0.1, scope: .spot), owner: "openspot/icon")
        }
    }

    func testAnActionWhoseIDStartsWithAnotherOfItsSpotIsInItsSubmenu() throws {
        let menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil, offered: icon()))

        XCTAssertEqual(menu.rows.map(\.title), ["Open", "New", "Change Icon"])
        XCTAssertEqual(menu.rows.last?.keyLabel, "›")
        XCTAssertEqual(menu.rows.last?.children.map(\.title), ["Draw…", "Choose File…", "Reset Icon"])
    }

    func testAPressOfARowWithChildrenOpensThemBesideItAndBackClosesThem() throws {
        var menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil, offered: icon()))
        menu.move(by: 2)

        XCTAssertNil(menu.press())
        let top = menu.shown.map(\.title)
        let inside = menu.submenu?.rows.map(\.title)
        let parent = menu.parent?.title
        menu.move(by: 1)
        let file = menu.press()?.action?.id
        XCTAssertTrue(menu.back())

        XCTAssertEqual(top, ["Open", "New", "Change Icon"])
        XCTAssertEqual(inside, ["Draw…", "Choose File…", "Reset Icon"])
        XCTAssertEqual(parent, "Change Icon")
        XCTAssertEqual(file, "change.file")
        XCTAssertNil(menu.submenu)
        XCTAssertEqual(menu.selectedRow?.title, "Change Icon")
        XCTAssertFalse(menu.back())
    }

    func testAJumpToAnEdgeStaysInsideAnOpenSubmenu() throws {
        var menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil, offered: icon()))
        menu.move(by: 1, toEdge: true)
        let lastTop = menu.selectedRow?.title
        XCTAssertNil(menu.press())

        menu.move(by: 1, toEdge: true)
        let lastInside = menu.selectedRow?.title
        menu.move(by: -1, toEdge: true)

        XCTAssertEqual(lastTop, "Change Icon")
        XCTAssertEqual(lastInside, "Reset Icon")
        XCTAssertEqual(menu.selectedRow?.title, "Draw…")
    }

    func testThePointerOpensTheSubmenuOfItsRowAndClosesItOnAnotherRow() throws {
        var menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil, offered: icon()))

        menu.point(at: 2)
        let opened = menu.submenu?.parent
        menu.pointSubmenu(at: 2)
        let picked = menu.selectedRow?.title
        menu.point(at: 2)
        let kept = menu.selectedRow?.title
        menu.point(at: 1)

        XCTAssertEqual(opened, 2)
        XCTAssertEqual(picked, "Reset Icon")
        XCTAssertEqual(kept, "Reset Icon")
        XCTAssertNil(menu.submenu)
        XCTAssertEqual(menu.selectedRow?.title, "New")
    }

    func testASearchFindsAChildByItsWordsUnderItsParentsTitle() throws {
        var menu = try XCTUnwrap(ActionMenu(spot: command(), item: nil, offered: icon()))

        menu.search("draw")

        XCTAssertEqual(menu.shown.map(\.title), ["Change Icon › Draw…"])
        XCTAssertEqual(menu.selectedRow?.action?.id, "change.draw")
        XCTAssertEqual(menu.selectedRow?.owner, "openspot/icon")
    }
}
