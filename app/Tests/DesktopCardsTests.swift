import XCTest
@testable import OpenspotCore

@MainActor
final class DesktopCardsTests: PanelCase {
    private func put(_ id: String, isOn: Bool = true) async throws {
        _ = try model.files.config.change { $0.arrangement.set(.desktop, isOn: isOn, of: id) }
        await model.reload()
    }

    private func set(_ key: String, _ value: String, of id: String) async throws {
        if model.runs.api == nil { takeCalls() }
        let work = try XCTUnwrap(model.runs.api?.work(for: .test(["setting", "set", "--spot", id, key, value])))
        let answer = await work()
        XCTAssertEqual(answer.code, 0, answer.errors)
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
        XCTAssertEqual(model.entries.first { $0.id == "clock" }?.isOnPanel, true)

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
        XCTAssertFalse(try rows("sum").contains { $0.key == "desktop" })
        XCTAssertEqual(try rows("clock").first { $0.key == "desktop" }?.value, "false")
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

        try await set("desktop-front", "true", of: "clock")

        XCTAssertEqual(host.desktops.last?.first?.isInFront, true)
        relaunch()
        await model.reload()
        XCTAssertEqual(host.desktops.last?.first?.isInFront, true)
        try await set("desktop-front", "false", of: "clock")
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

    func testEachSetupKeepsItsOwnDesktopCards() {
        var setup = Setup()
        setup.arrangement.set(.desktop, isOn: true, of: "clock")

        XCTAssertEqual(setup.arrangement.desktop, ["clock"])
        XCTAssertEqual(Setup().arrangement.desktop, [])
        XCTAssertEqual(setup.sent.arrangement.desktop, ["clock"])
    }

    func testAMoveToTheFrontIsOfferedOnlyBehindTheWindowsAndTheWayBackOnlyInFront() async throws {
        try script("clock", toml: "title = 'Clock'", TestSpot.frame)
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("openspot.spot/place.sh"), toml: "title = 'Place'\n\n[actions.up]\ntitle = 'Move to Front'\noffers = ['actions behind']\n\n[actions.down]\ntitle = 'Move to Back'\noffers = ['actions in-front']")
        let moves = { Set(self.model.desktopMenu(of: "clock").flatMap { $0 }.map(\.title)).intersection(["Move to Front", "Move to Back"]) }
        await model.reload()
        XCTAssertEqual(moves(), [])

        try await put("clock")
        XCTAssertEqual(moves(), ["Move to Front"])

        try await set("desktop-front", "true", of: "clock")
        XCTAssertEqual(moves(), ["Move to Back"])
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
}
