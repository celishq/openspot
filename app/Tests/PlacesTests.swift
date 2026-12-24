import XCTest
@testable import OpenspotCore

@MainActor
final class PlacesTests: PanelCase {
    private func entry(_ id: String) throws -> SpotsModel.Entry {
        try XCTUnwrap(model.entries.first { $0.id == id })
    }

    private func logged(_ name: String) -> String {
        "echo \"$1\" >> '\(folder.appendingPathComponent(name).path)'"
    }

    func testASpotWithNoOffersCanBeACardInTheMenuBarAndAFloat() async throws {
        try script("shelf", toml: "title = 'Shelf'\nplaces = ['card', 'menubar']", "\(TestSpot.frame)")
        _ = try model.files.config.change { $0.arrangement.set(isInMenuBar: true, of: "shelf") }
        await model.reload()

        XCTAssertTrue(try entry("shelf").isOnPanel)
        XCTAssertEqual(model.menuBarMarks.map(\.id), ["shelf"])
        let settings = try XCTUnwrap(try entry("shelf").spot.rows)
        XCTAssertEqual(settings.keys.map(\.act), [.open, .float])
        XCTAssertEqual(settings.rows(in: model.config, secrets: [:]).map(\.key), ["open", "float", "openspot.desktop", "search", "menubar", "alias"])
        model.float("shelf")
        XCTAssertEqual(host.floats, ["shelf"])
    }

    func testASpotThatStartsInTheMenuBarShowsThereOnlyWhileItsFrameHasABlockForIt() async throws {
        let block = folder.appendingPathComponent("block").path
        try script("tea", toml: "title = 'Tea'\nplaces = ['card', 'menubar']\nmenubar = true\n[on]\n\"openspot.panel.open\" = true", "printf 'frame=\\nactive=true\\n\\n'; cat '\(block)'")
        try "text=left\nclass=menubar:flex\nvalue=3:42\n".write(toFile: block, atomically: true, encoding: .utf8)
        await model.reload()
        XCTAssertTrue(model.menuBarMarks.isEmpty)
        model.isShown = true
        model.panelWillShow()
        try await wait("the mark of its block") { self.model.menuBarMarks.map(\.mark.content) == [.text("3:42")] }

        try "".write(toFile: block, atomically: true, encoding: .utf8)
        model.runsByID["tea"]?.show(need: .change, tells: false)

        try await wait("no mark without the block") { self.model.menuBarMarks.isEmpty }
    }

    func testTheSwitchOfASpotThatStartsInTheMenuBarIsOnUntilThePersonTurnsItOff() async throws {
        try script("tea", toml: "title = 'Tea'\nplaces = ['card', 'menubar']\nmenubar = true", "printf 'frame=\\nactive=true\\n'")
        await model.reload()
        let row = { try XCTUnwrap(try XCTUnwrap(try self.entry("tea").spot.rows).rows(in: self.model.config, secrets: [:]).first { $0.key == "menubar" }) }
        XCTAssertEqual(try row().value, "true")
        XCTAssertEqual(try row().title, "Show in the menu bar")
        XCTAssertEqual(model.runs.menuBar, ["tea"])

        _ = try model.files.config.change { $0.arrangement.set(isInMenuBar: false, of: "tea") }
        await model.reload()

        XCTAssertEqual(try row().value, "false")
        XCTAssertEqual(model.runs.menuBar, [])
    }

    func testAnOldConfigThatOpensASpotInAWindowLoadsAndItsSheetOpensInThePanel() async throws {
        try script("shelf", toml: "title = 'Shelf'\nplaces = ['card']", "printf 'item=a\\ntitle=Apple\\n'")
        try FileManager.default.createDirectory(at: model.files.config.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "[[spots]]\nid = \"shelf\"\nwindow = true\n".write(to: model.files.config.url, atomically: true, encoding: .utf8)
        await model.reload()
        XCTAssertEqual(model.config.faults, [])
        model.isShown = true
        model.panelWillShow()

        model.press("shelf")

        try await wait("the sheet in the panel") { self.model.openSheetID == "shelf" }
    }

    func testASpotStartsAtTheSizeItsManifestNamesUntilThePersonPicksAnother() async throws {
        try script("clock", toml: "title = 'Clock'\nsize = 'large'", "\(TestSpot.frame)")
        await model.reload()
        XCTAssertEqual(try entry("clock").size, .large)

        _ = try model.files.config.change { $0.arrangement.set(size: .small, of: "clock") }
        await model.reload()

        XCTAssertEqual(try entry("clock").size, .small)
    }

    func testASizeThatIsNoSizeIsAFaultThatNamesTheSizes() async throws {
        try script("clock", toml: "title = 'Clock'\nsize = 'huge'", "\(TestSpot.frame)")
        await model.reload()

        XCTAssertEqual(try entry("clock").spot.fault?.faults, ["Clock has size = \"huge\". Write one of \(SpotSize.names)."])
    }

    func testASpotThatNamesNoMenuBarShowsInNoneThoughTheConfigAsksAndItsSheetMayFloat() async throws {
        try script("plain", toml: "title = 'Plain'", "\(TestSpot.frame)")
        _ = try model.files.config.change {
            $0.arrangement.set(isInMenuBar: true, of: "plain")
        }
        await model.reload()

        let rows = try XCTUnwrap(try entry("plain").spot.rows).rows(in: model.config, secrets: [:])
        XCTAssertEqual(rows.map(\.key), ["open", "float", "openspot.desktop", "search", "alias"])
        XCTAssertEqual(model.menuBarMarks.map(\.id), [])
    }

    func testASpotThatAddsActionsToThingsHasAContextMenuSwitchThatIsOnUntilTurnedOff() async throws {
        try script("feeds", toml: "title = 'Feeds'\n\n[actions.add]\ntitle = 'Add feed'\noffers = ['attachments']\ninputs.url = { type = 'url', required = true }", "true")
        await model.reload()

        let isOn = { try XCTUnwrap(try self.entry("feeds").spot.rows).rows(in: self.model.config, secrets: [:]).first { $0.key == "menu" }?.value }
        XCTAssertEqual(try isOn(), "true")

        _ = try model.files.config.change { $0.arrangement.set(.menu, isOn: false, of: "feeds") }
        await model.reload()

        XCTAssertEqual(try isOn(), "false")
    }

    func testACoreSpotThatHidesAPlaceGetsNoCardOnThePanel() throws {
        let spot = Spot(id: "tab", name: "Tab", url: URL(fileURLWithPath: "/tab.sh"))
        var hides = SpotChoices()
        hides.set(.menu, isOn: false, of: "tab")
        var named = SpotChoices()
        named.arrange(["tab"])
        let isOnPanel = { SpotsModel.Entry(spot: spot, run: nil, choice: $0, isCore: true).isOnPanel }

        XCTAssertEqual([SpotChoices(), hides, named].map(isOnPanel), [false, false, true])
    }

    func testOnlyASpotWithASheetOffersAFloat() throws {
        try script("move", toml: "places = ['card']\n[actions.left]\ntitle = 'Left'", "")
        try script("board", toml: "places = ['card']", "")

        let spots = try SpotsFolder(url: spots).scan().spots

        XCTAssertEqual(spots.map(\.id), ["board", "move"])
        XCTAssertEqual(spots.map { $0.offers(.float) }, [true, false])
    }

    func testASpotThatSaysSheetFalseHasNoSheetNoFloatAndNoKeyForOne() async throws {
        try script("desk", toml: "title = 'Desk'\nsheet = false\n[settings]\nfloat = { default = 'option+cmd+v' }", "")
        await model.reload()

        let desk = try entry("desk").spot
        XCTAssertFalse(desk.hasSheet)
        XCTAssertFalse(desk.offers(.float))
        XCTAssertNil(desk.floatKey)
        XCTAssertEqual(try XCTUnwrap(desk.rows).rows(in: model.config, secrets: [:]).map(\.key), ["open", "openspot.desktop", "search", "alias"])
        XCTAssertEqual(desk.unknownKeys, [])
    }

    func testASheetThatIsNoSwitchRefusesTheSpot() throws {
        try script("desk", toml: "sheet = 'never'", "")

        let refused = try SpotsFolder(url: spots).scan().refused

        XCTAssertEqual(refused.map(\.reason), ["Desk cannot load: spot.toml: sheet takes true or false, such as sheet = false."])
    }

    func testASpotWithNoCardHasAnOpenRowOnlyWhileItsKeyIsSet() async throws {
        try script("sum", toml: "title = 'Sum'\nplaces = ['search']", "\(TestSpot.frame)")
        await model.reload()
        let keys = { try XCTUnwrap(try self.entry("sum").spot.rows).rows(in: self.model.config, secrets: [:]).filter { $0.kind == .key }.map(\.key) }
        XCTAssertEqual(try keys(), ["float"])

        try model.files.config.assign(try XCTUnwrap(Trigger(text: "ctrl+option+k")), to: "sum", act: .open)
        await model.reload()

        XCTAssertEqual(try keys(), ["open", "float"])
    }

    func testACardOfOtherSpotsPressAndToAreUnknownKeysThatTheLoadSkips() throws {
        try script("cups", toml: "[on]\nevery = 60", "")
        try script("board", toml: "'grid.large' = ['cups cups']\nto = 'cups'", "")
        try script("pressed", toml: "press = 'open'", "")
        try script("led", toml: "to = 'cups'", "")

        let scan = try SpotsFolder(url: spots).scan()

        XCTAssertEqual(scan.spots.map(\.id), ["board", "cups", "led", "pressed"])
        XCTAssertEqual(scan.spots.map(\.unknownKeys), [["grid.large", "to"], [], ["to"], ["press"]])
    }

    func testReturnOnASpotWithNoCommandOpensItsSheetWhichAsksShowThoughItListsNoSheetOpen() async throws {
        try script("plain", toml: "title = 'Plain'", logged("plain"))
        try script("counted", toml: "title = 'Counted'\n[on]\n\"openspot.panel.open\" = true", "\(logged("counted"))\nexit 0")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        try await wait("the panel read") { self.log("counted") == ["show"] && !self.model.runs.isShowing }

        model.press("plain")
        try await wait("the sheet of plain") { self.model.openSheetID == "plain" }
        model.closeSheet(moving: false)
        model.run(try entry("counted"))
        try await wait("the sheet of counted") { self.model.openSheetID == "counted" }

        XCTAssertEqual(log("plain"), ["show"])
        XCTAssertFalse(log("counted").contains("press"))
    }

    func testACardPressTheOpenKeyAndABareSlashCommandAllRunTheOneCommand() async throws {
        try script("wipe", toml: "title = 'Wipe'\n[actions.wipe]\ntitle = 'Wipe'\n\(TestSpot.sheet)\ncommand = ['wipe']", "[ \"$1\" = show ] && { \(TestSpot.frame); exit 0; }\n\(logged("wipe"))")
        _ = try model.files.config.change {
            $0.assign(.tap(.option), to: "wipe", act: .command("wipe"))
            $0.arrangement.set(isOnPanel: true, of: "wipe")
        }
        await model.reload()
        model.isShown = true
        model.panelWillShow()

        model.tap("wipe")
        try await wait("the press") { self.log("wipe") == ["wipe"] }
        model.press(GlobalKey(spot: "wipe", act: .open, trigger: .key(try XCTUnwrap(Shortcut(text: "ctrl+option+w")))))
        try await wait("the open key") { self.log("wipe") == ["wipe", "wipe"] }
        model.isShown = true
        model.panelWillShow()
        model.query = "/wipe"
        model.selection = .card(0)
        model.runSelected()

        try await wait("the slash command") { self.log("wipe") == ["wipe", "wipe", "command"] }
        XCTAssertNil(model.openSheetID)
    }

    func testACardPressAndTheOpenKeyOpenTheSheetOfASpotWithNoCommand() async throws {
        try script("note", toml: "title = 'Note'", logged("note"))
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: "note") }
        await model.reload()
        model.isShown = true
        model.panelWillShow()

        model.tap("note")
        try await wait("the sheet from the card") { self.model.openSheetID == "note" }
        model.closeSheet(moving: false)
        model.press(GlobalKey(spot: "note", act: .open, trigger: .key(try XCTUnwrap(Shortcut(text: "ctrl+option+n")))))
        try await wait("the sheet from the open key") { self.model.openSheetID == "note" }

        XCTAssertFalse(log("note").contains("press"))
    }

    func testAClickOnAMenuBarItemHangsTheSheetUnderItAndASecondClickClosesIt() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.pour]\ntitle = 'Pour'\n\(TestSpot.sheet)", "\(TestSpot.frame)")
        _ = try model.files.config.change { $0.arrangement.set(isInMenuBar: true, of: "cups") }
        await model.reload()
        model.openFromMenuBar("cups")
        XCTAssertEqual(host.hangs, ["cups"])
        XCTAssertEqual(host.floats, [])
        XCTAssertNil(model.recording)
        try await wait("the hung sheet") { self.model.runs.floating.contains("cups") }

        model.openFromMenuBar("cups")

        XCTAssertFalse(model.runs.floating.contains("cups"))
        XCTAssertEqual(host.hangs, ["cups"])
    }

    func testOpenspotAsksASpotOnlyWhileACardOfItShowsOnThePanel() async throws {
        try script("shown", toml: "[on]\nevery = 600", "\(logged("shown"))\nprintf 'text=a\\nvalue=1\\n'")
        try script("hidden", toml: "[on]\nevery = 600", "\(logged("hidden"))\nprintf 'text=a\\nvalue=1\\n'")
        _ = try model.files.config.change {
            $0.arrangement.set(isOnPanel: true, of: "shown")
            $0.arrangement.set(isOnPanel: false, of: "hidden")
        }
        await model.reload()
        XCTAssertEqual(log("shown"), [])

        model.isShown = true
        model.panelWillShow()

        try await wait("the read of the card") { self.log("shown").count == 1 && !self.model.runs.isShowing }
        XCTAssertEqual(log("shown"), ["every"])
        XCTAssertEqual(log("hidden"), [])
    }
}
