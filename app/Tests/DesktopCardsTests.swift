import XCTest
@testable import OpenspotCore

@MainActor
final class DesktopCardsTests: PanelCase {
    private func put(_ id: String, isOn: Bool = true) async throws {
        _ = try model.files.config.change { $0.arrangement.set(.desktop, isOn: isOn, of: id) }
        await model.reload()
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

    func testEachSetupKeepsItsOwnDesktopCards() {
        var setup = Setup()
        setup.arrangement.set(.desktop, isOn: true, of: "clock")

        XCTAssertEqual(setup.arrangement.desktop, ["clock"])
        XCTAssertEqual(Setup().arrangement.desktop, [])
        XCTAssertEqual(setup.sent.arrangement.desktop, ["clock"])
    }
}
