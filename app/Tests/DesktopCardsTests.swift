import XCTest
@testable import OpenspotCore

@MainActor
final class DesktopCardsTests: PanelCase {
    private func put(_ id: String, isOn: Bool = true) async throws {
        _ = try model.files.config.change { $0.arrangement.set(.desktop, isOn: isOn, of: id) }
        await model.reload()
    }

    private func call(_ words: String...) async throws -> CommandAnswer {
        if model.runs.api == nil { takeCalls() }
        let work = try XCTUnwrap(model.runs.api?.work(for: .test(words)))
        return await work()
    }

    private func logs(_ name: String) -> String {
        "echo \"$1\" >> '\(folder.appendingPathComponent(name).path)'\n\(TestSpot.frame)"
    }

    func testACardGoesToTheDesktopWhenThePersonTurnsThePlaceOnAndStaysOnThePanel() async throws {
        try script("clock", toml: "title = 'Clock'\nsize = 'wide'", TestSpot.frame)
        await model.reload()
        XCTAssertEqual(host.desktops, [])

        try await put("clock")

        XCTAssertEqual(host.desktops, [[DesktopCard(id: "clock", size: .wide)]])
        XCTAssertEqual(model.entries.first { $0.id == "clock" }?.wantsPanel, true)

        try await put("clock", isOn: false)

        XCTAssertEqual(host.desktops.last, [])
    }

    func testANewSizeOfACardOnTheDesktopReachesTheDesktop() async throws {
        try script("clock", toml: "title = 'Clock'\nsize = 'wide'", TestSpot.frame)
        try await put("clock")

        _ = try model.files.config.change { $0.arrangement.set(size: .small, of: "clock") }
        await model.reload()

        XCTAssertEqual(host.desktops.last, [DesktopCard(id: "clock", size: .small)])
    }

    func testOnlyASpotWithACardHasThePlaceAndNoManifestTurnsItOn() async throws {
        try script("sum", toml: "title = 'Sum'\nplaces = ['search']", TestSpot.frame)
        try script("clock", toml: "title = 'Clock'", TestSpot.frame)
        try await put("sum")

        let rows = { (id: String) in try XCTUnwrap(self.model.entries.first { $0.id == id }?.spot.rows).rows(in: self.model.config, secrets: [:]) }
        XCTAssertFalse(try rows("sum").contains { $0.key == SpotPlace.desktop.key })
        XCTAssertEqual(try rows("clock").first { $0.key == SpotPlace.desktop.key }?.value, "false")
        XCTAssertEqual(host.desktops, [])
        XCTAssertFalse(SpotPlace.authored.contains(.desktop))
    }

    func testACoveredCardRunsNothingAndCatchesUpWhenItShows() async throws {
        try script("load", toml: "title = 'Load'\n[on]\n\"openspot.panel.open\" = true\n\"openspot.power.change\" = true\nskip-while-hidden = [\"openspot.power.change\"]", logs("load"))
        try await put("load")
        model.runs.raise(.named(EventName.powerChange, value: "battery"))
        XCTAssertFalse(model.runs.isShowing)
        XCTAssertEqual(log("load"), [])

        model.desktopShows(["load"])
        try await wait("the catch-up") { self.log("load") == ["show"] && !self.model.runs.isShowing }

        model.runs.raise(.named(EventName.powerChange, value: "ac"))
        try await wait("the event in sight") { self.log("load").count == 2 && !self.model.runs.isShowing }

        model.desktopShows([])
        model.runs.raise(.named(EventName.powerChange, value: "battery"))
        XCTAssertFalse(model.runs.isShowing)
        XCTAssertEqual(log("load").count, 2)
    }

    func testAPressOfACardWithASheetFloatsItAndLeavesThePanelClosed() async throws {
        try script("fruit", toml: "title = 'Fruit'", "printf 'item=a\\ntitle=Apple\\n'")
        try await put("fruit")

        model.pressDesktopCard("fruit")

        try await wait("the float") { self.host.floats == ["fruit"] }
        XCTAssertEqual(host.shows + host.presents, 0)
    }

    func testTheMenuOffersToPutACardOnTheDesktopOrToRemoveIt() async throws {
        try script("clock", toml: "title = 'Clock'", TestSpot.frame)
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("openspot.spot/place.sh"), toml: "title = 'Place'\n\n[actions.put]\ntitle = 'Put on Desktop'\noffers = ['actions off-desktop']\n\n[actions.take]\ntitle = 'Remove from Desktop'\noffers = ['actions on-desktop']")
        await model.reload()
        let titles = {
            self.model.isShown = true
            self.model.panelWillShow()
            self.model.selection = .card(try XCTUnwrap(self.model.visible.firstIndex { $0.id == "clock" }))
            XCTAssertTrue(self.model.handleKey(ActionKey(name: "k", isCommand: true)))
            let titles = self.model.menu?.rows.map(\.title) ?? []
            self.model.closeMenu()
            try await self.wait("the menu to close") { self.model.menu == nil }
            return Set(titles).intersection(["Put on Desktop", "Remove from Desktop"])
        }
        let before = try await titles()
        XCTAssertEqual(before, ["Put on Desktop"])

        try await put("clock")

        let after = try await titles()
        XCTAssertEqual(after, ["Remove from Desktop"])
    }

    func testAMovedCardKeepsItsPlaceAfterTheAppStartsAgainAndLeavesNoMarkOnThePanel() async throws {
        try script("clock", toml: "title = 'Clock'", TestSpot.frame)
        try await put("clock")
        let cells = model.entries.first { $0.id == "clock" }?.cells
        let place = DesktopPlace(display: "A-1", cell: PanelCell(row: 3, column: 5))

        model.moveDesktopCards(to: ["clock": place])

        XCTAssertEqual(host.desktops.last?.first?.place, place)
        XCTAssertEqual(model.entries.first { $0.id == "clock" }?.cells, cells)
        relaunch()
        await model.reload()
        XCTAssertEqual(host.desktops.last?.first?.place, place)
    }

    func testACardOnTheDesktopTakesASizeOfItsOwnAndThePanelKeepsIts() async throws {
        try script("clock", toml: "title = 'Clock'\nsize = 'wide'", TestSpot.frame)
        try await put("clock")
        let choice = try XCTUnwrap(model.desktopSizes(of: "clock"))
        let large = SpotTokens.width(columns: SpotSize.large.columns) - SpotTokens.width(columns: SpotSize.wide.columns)
        XCTAssertEqual(choice.nearest(to: choice.corner(movedBy: CGSize(width: large, height: SpotTokens.cell))), .large)
        XCTAssertEqual(choice.nearest(to: choice.corner(movedBy: .zero)), .wide)
        let place = DesktopPlace(display: "A-1", cell: PanelCell(row: 1, column: 0))

        model.moveDesktopCards(to: ["clock": place], resizing: "clock", to: .large)

        XCTAssertEqual(host.desktops.last, [DesktopCard(id: "clock", size: .large, place: place)])
        XCTAssertEqual(model.entries.first { $0.id == "clock" }?.size, .wide)
        relaunch()
        await model.reload()
        XCTAssertEqual(host.desktops.last?.first?.size, .large)
        XCTAssertEqual(model.desktopSizes(of: "clock")?.start, .large)
    }

    func testACardGoesOverTheWindowsAndBackBehindThemAndKeepsThat() async throws {
        try script("clock", toml: "title = 'Clock'", TestSpot.frame)
        try await put("clock")
        XCTAssertEqual(host.desktops.last?.first?.isInFront, false)

        _ = try await call("desktop", "on", "clock", "--front")

        XCTAssertEqual(host.desktops.last?.first?.isInFront, true)
        relaunch()
        await model.reload()
        XCTAssertEqual(host.desktops.last?.first?.isInFront, true)
        _ = try await call("desktop", "on", "clock")
        XCTAssertEqual(host.desktops.last?.first?.isInFront, false)
    }

    func testTheMenuOfADesktopCardHoldsItsActionsAndNoneThatNeedsThePanel() async throws {
        try script("clock", toml: "title = 'Clock'\n[actions.wind]\ntitle = 'Wind'\n[settings]\ncity = 'text'\n\(TestSpot.sheet)", logs("clock"))
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("openspot.spot/place.sh"), toml: "title = 'Place'\n\n[actions.take]\ntitle = 'Remove from Desktop'\noffers = ['actions on-desktop']")
        try await put("clock")

        let rows = model.desktopMenu(of: "clock").flatMap { $0 }

        let titles = rows.map(\.title)
        XCTAssertTrue(Set(["Wind", "Remove from Desktop"]).isSubset(of: titles), "\(titles)")
        XCTAssertFalse(rows.contains { [.hide, .alias, .open, .history].contains($0.action?.kind) }, "\(titles)")
        model.pressDesktopMenu(try XCTUnwrap(rows.first { $0.title == "Wind" }), of: "clock")
        try await wait("the action to run") { self.log("clock").contains("wind") }
    }

    func testASharedSetupLeavesOutWhichDisplayACardSitsOn() {
        var setup = Setup()
        setup.arrangement.set(.desktop, isOn: true, of: "clock")
        setup.arrangement.changeDesktop(of: "clock") { $0.place = DesktopPlace(display: "A-1", cell: PanelCell(row: 1, column: 1)) }

        XCTAssertNil(setup.sent.arrangement.desktop(of: "clock").place)
        XCTAssertEqual(setup.sent.arrangement.desktop, ["clock"])
    }

    func testAMoveToTheFrontIsOfferedOnlyBehindTheWindowsAndTheWayBackOnlyInFront() async throws {
        try script("clock", toml: "title = 'Clock'", TestSpot.frame)
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("openspot.spot/place.sh"), toml: "title = 'Place'\n\n[actions.up]\ntitle = 'Move to Front'\noffers = ['actions desktop-back']\n\n[actions.down]\ntitle = 'Move to Back'\noffers = ['actions desktop-front']")
        let moves = { Set(self.model.desktopMenu(of: "clock").flatMap { $0 }.map(\.title)).intersection(["Move to Front", "Move to Back"]) }
        await model.reload()
        XCTAssertEqual(moves(), [])

        try await put("clock")
        XCTAssertEqual(moves(), ["Move to Front"])

        _ = try await call("desktop", "on", "clock", "--front")
        XCTAssertEqual(moves(), ["Move to Back"])
    }

    func testTheDesktopCommandPutsACardThereMovesItAndTakesItOff() async throws {
        try script("clock", toml: "title = 'Clock'", TestSpot.frame)
        try script("sum", toml: "title = 'Sum'\nplaces = ['search']", TestSpot.frame)
        await model.reload()
        let state = { try await self.call("desktop", "list", "--json").output }

        let on = try await call("desktop", "on", "clock")
        XCTAssertEqual(on.output, "Clock is on the desktop, behind your windows.\n")
        XCTAssertEqual(host.desktops.last?.map(\.isInFront), [false])

        let front = try await call("desktop", "on", "clock", "--front")
        XCTAssertEqual(front.output, "Clock is on the desktop, in front of your windows.\n")
        XCTAssertEqual(host.desktops.last?.map(\.isInFront), [true])
        let shown = try await state()
        XCTAssertTrue(shown.contains("\"front\":true") && !shown.contains("sum"), shown)

        let off = try await call("desktop", "off", "clock")
        XCTAssertEqual(off.output, "Clock is off the desktop.\n")
        XCTAssertEqual(host.desktops.last, [])
        let hidden = try await state()
        XCTAssertTrue(hidden.contains("\"desktop\":false") && hidden.contains("\"front\":false"), hidden)
    }

    func testTheDesktopCommandRefusesASpotWithNoCardAndOneThatIsNotThere() async throws {
        try script("sum", toml: "title = 'Sum'\nplaces = ['search']", TestSpot.frame)
        await model.reload()

        let sum = try await call("desktop", "on", "sum")
        let gone = try await call("desktop", "off", "gone")

        XCTAssertEqual(sum.code, 1)
        XCTAssertTrue(sum.errors.contains("sum has no card"), sum.errors)
        XCTAssertEqual(gone.code, 1)
        XCTAssertTrue(gone.errors.contains("You have no spot `gone`"), gone.errors)
    }

    func testASpotMayHaveASettingOfItsOwnNamedDesktop() async throws {
        try script("clock", toml: "title = 'Clock'\n[settings]\ndesktop = 'text'", TestSpot.frame)
        await model.reload()

        let set = try await call("setting", "set", "--spot", "clock", "desktop", "beach")
        let get = try await call("setting", "get", "--spot", "clock", "desktop")

        XCTAssertEqual(set.code, 0, set.errors)
        XCTAssertEqual(get.output, "beach\n")
        XCTAssertEqual(host.desktops.last ?? [], [])
        let rows = try XCTUnwrap(model.entries.first { $0.id == "clock" }?.spot.rows).rows(in: model.config, secrets: [:])
        XCTAssertEqual(rows.filter { $0.group == .own }.map(\.key), ["desktop"])
        XCTAssertEqual(rows.first { $0.group == .place(.desktop) }?.value, "false")
    }

    func testASwitchOfAPlaceAlwaysReadsBack() async throws {
        try script("clock", toml: "title = 'Clock'\nplaces = ['card', 'menubar']\nmenubar = true", TestSpot.frame)
        try script("tea", toml: "title = 'Tea'\nplaces = ['card', 'menubar']", TestSpot.frame)
        try script("sum", toml: "title = 'Sum'", TestSpot.frame)
        await model.reload()
        let read = { (id: String, key: String) in try await self.call("setting", "get", "--spot", id, key).output }

        let unset = [try await read("clock", "menubar"), try await read("tea", "menubar"), try await read("sum", "menubar"), try await read("clock", "search")]
        XCTAssertEqual(unset, ["true\n", "false\n", "false\n", "true\n"])

        _ = try await call("setting", "set", "--spot", "clock", "menubar", "false")
        let off = try await read("clock", "menubar")
        XCTAssertEqual(off, "false\n")
    }

    func testThePanelIsNoSettingAndTheRefusalNamesItsCommands() async throws {
        try script("clock", toml: "title = 'Clock'", TestSpot.frame)
        await model.reload()

        let set = try await call("setting", "set", "--spot", "clock", "panel", "true")
        let get = try await call("setting", "get", "--spot", "clock", "panel")

        XCTAssertNotEqual(set.code, 0)
        XCTAssertTrue(set.errors.contains("openspot panel top clock") && set.errors.contains("openspot panel off clock"), set.errors)
        XCTAssertNotEqual(get.code, 0)
        XCTAssertTrue(get.errors.contains("openspot panel list"), get.errors)
        XCTAssertNil(model.config.setting("panel", of: "clock"))
    }

    func testARenamedSpotKeepsEachChoice() {
        var choices = SpotChoices()
        choices.set(size: .large, of: "clock")
        choices.set(.searchItems, isOn: false, of: "clock")
        choices.changeDesktop(of: "clock") { $0.place = DesktopPlace(display: "A-1", cell: PanelCell(row: 1, column: 1)) }

        choices.rename("clock", to: "watch")

        XCTAssertEqual(choices.size(of: "watch"), .large)
        XCTAssertEqual(choices.isOn(.searchItems, of: "watch", over: SpotChoices()), false)
        XCTAssertEqual(choices.desktop(of: "watch").place?.display, "A-1")
        XCTAssertFalse(choices.names("clock"))
    }

    func testATableOfTheDesktopThatCannotBeReadIsAFaultThatNamesTheSpot() {
        XCTAssertNil(DesktopChoice(.table(["size": .string("huge")])))
        XCTAssertNil(DesktopChoice(.table(["odd": .boolean(true)])))
        XCTAssertNil(DesktopChoice(.boolean(true)))
        XCTAssertEqual(DesktopChoice(.table(["on": .boolean(true), "size": .string("wide")]))?.size, .wide)
    }

    func testTheMenuOfADesktopCardIsTheSameUnderAParkedSheet() async throws {
        try script("fruit", toml: "title = 'Fruit'", "printf 'item=a\\ntitle=Apple\\n'")
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("openspot.spot/place.sh"), toml: "title = 'Place'\n\n[actions.take]\ntitle = 'Remove from Desktop'\noffers = ['actions on-desktop']")
        try await put("fruit")
        let titles = { self.model.desktopMenu(of: "fruit").flatMap { $0 }.map(\.title) }
        let resting = titles()
        XCTAssertTrue(resting.contains("Remove from Desktop"))
        showPanel()
        model.press("fruit")
        try await wait("the open sheet") { self.model.transition.phase == .open }

        model.panelWillHide()
        model.panelDidHide()

        XCTAssertEqual(model.openSheetID, "fruit")
        XCTAssertEqual(titles(), resting)
    }

    func testAPressOfADesktopCardRunsItsCommandUnderItsParkedSheet() async throws {
        try script("note", toml: "title = 'Note'\n\(TestSpot.sheet)\n[actions.add]\ntitle = 'Add'", "case \"$1\" in show) printf 'item=one\\ntitle=One\\n' ;; add) echo add >> '\(folder.appendingPathComponent("note").path)' ;; esac")
        try await put("note")
        showPanel()
        model.run(.open, on: SpotsModel.Target(entry: try XCTUnwrap(model.entry("note")), item: nil))
        try await wait("the open sheet") { self.model.transition.phase == .open }
        model.panelWillHide()
        model.panelDidHide()
        XCTAssertEqual(model.openSheetID, "note")

        model.pressDesktopCard("note")

        try await wait("the command") { self.log("note") == ["add"] }
    }
}
