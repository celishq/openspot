import XCTest
@testable import OpenspotCore

@MainActor
final class SettingsEntryTests: PanelCase {
    private var book: SettingsBook {
        model.settingsBook
    }

    private func open(selecting id: String) async throws {
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == id }))
    }

    private func pressFix(_ link: String) throws {
        model.toast(.failure("Openspot cannot do that.", fix: .url(try XCTUnwrap(URL(string: link)))))
        model.toasts.press(try XCTUnwrap(model.toasts.queue.last).id)
    }

    func testCommandReturnOnACardOpensNoSettings() async throws {
        try script("draw", toml: "title = 'Draw'", "printf 'item=own\\ntitle=Own\\n'")
        try await open(selecting: "draw")

        XCTAssertEqual(model.hint.text, "⏎ Open   ⌘, Settings")
        _ = model.handleKey(ActionKey(name: "return", isCommand: true))

        XCTAssertFalse(model.isHubOpen)
    }

    func testCommandCommaOnACardOpensSettingsAtItsSpot() async throws {
        try script("draw", toml: "title = 'Draw'", "printf 'item=own\\ntitle=Own\\n'")
        try await open(selecting: "draw")

        XCTAssertTrue(model.handleKey(ActionKey(name: ",", isCommand: true)))

        XCTAssertTrue(model.isHubOpen)
        XCTAssertEqual(book.page, .spotOf("draw"))
    }

    func testTheHintNamesNoSettingsKeyWhenASpotIsBoundToCommandComma() async throws {
        try script("draw", toml: "title = 'Draw'", "printf 'item=own\\ntitle=Own\\n'")
        try script("keys", toml: "title = 'Keys'", "printf 'item=a\\ntitle=Apple\\n'")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("config"), withIntermediateDirectories: true)
        try "[[spots]]\nid = \"draw\"\npanel = true\n\n[[spots]]\nid = \"keys\"\nkey = \"cmd+,\"\n".write(to: folder.appendingPathComponent("config/config.toml"), atomically: true, encoding: .utf8)
        try await open(selecting: "draw")

        XCTAssertEqual(model.hint.text, "⏎ Open")
    }

    func testCommandCommaInASheetOpensSettingsAtTheSpotOfTheSheet() async throws {
        try script("draw", toml: "title = 'Draw'", "printf 'item=own\\ntitle=Own\\n'")
        try await open(selecting: "draw")
        model.pushFirst("draw", moving: false)
        try await wait("the sheet") { self.model.openSheetID == "draw" }

        XCTAssertTrue(model.handleKey(ActionKey(name: ",", isCommand: true)))

        XCTAssertTrue(model.isHubOpen)
        XCTAssertEqual(book.page, .spotOf("draw"))
    }

    func testASheetNamesItsSettingsInTheHintAndInTheMenuOfARow() async throws {
        try script("draw", toml: "title = 'Draw'", "printf 'item=own\\ntitle=Own\\n'")
        try await open(selecting: "draw")
        model.pushFirst("draw", moving: false)
        try await wait("the sheet") { self.model.openSheetID == "draw" && self.model.openSheet?.list.shown.isEmpty == false }

        XCTAssertTrue(model.hint.text.contains("⌘, Settings"), model.hint.text)
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let row = try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == "Settings" }, "\(model.menu?.shown.map(\.title) ?? [])")
        model.pressMenu(row: row)

        XCTAssertEqual(book.page, .spotOf("draw"))
    }

    func testTheSettingsActionOfACardOpensSettingsAtItsSpot() async throws {
        try script("draw", toml: "title = 'Draw'", "printf 'item=own\\ntitle=Own\\n'")
        await model.reload()

        XCTAssertTrue(model.openSettings(at: .spotOf("draw")))

        XCTAssertTrue(model.isHubOpen)
        XCTAssertEqual(book.page, .spotOf("draw"))
        XCTAssertNil(model.openSheetID)
    }

    func testTheWindowOpensOnTheSettingsPageItWasAskedFor() async throws {
        try script("draw", toml: "title = 'Draw'", "printf 'item=own\\ntitle=Own\\n'")
        await model.reload()

        XCTAssertTrue(model.openSettings(at: .spotOf("draw")))

        XCTAssertEqual(host.hubOpenings, [FakeHost.hubLook(of: model)])
    }

    func testOpeningTheSheetOfASpotOfCommandsWithNoSheetOpensSettingsAtItsSpot() async throws {
        try script("windows", toml: "title = 'Windows'\n[actions.left]\ntitle = 'Left'\n[actions.right]\ntitle = 'Right'", "")
        await model.reload()
        model.isShown = true
        model.panelWillShow()

        model.pushFirst("windows", moving: true)

        XCTAssertEqual(book.page, .spotOf("windows"))
        XCTAssertNil(model.openSheetID)
    }

    func testAFixOfAMacAccessOpensSettingsAtThatAccess() async throws {
        await model.reload()

        try pressFix("x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")
        try await wait("Settings at Screen Recording") { self.book.page == .accessOf(.screen) }
        try pressFix("x-apple.systempreferences:com.apple.LoginItems-Settings.extension")
        try await wait("Settings at the helper") { self.book.page == .accessOf(.helper) }

        XCTAssertEqual(host.opened, [])
    }

    func testAFixThatIsNoMacAccessStillOpensItsLink() async throws {
        await model.reload()

        try pressFix("https://openspot.app/help")

        XCTAssertEqual(host.opened, [URL(string: "https://openspot.app/help")])
    }

    func testAFixOfAKeyOpensSettingsAtGeneral() async throws {
        await model.reload()

        model.toast(.failure("Openspot cannot use `ctrl+space` to open, because another app uses it. Choose another key.", fix: .settings(.general)))
        model.toasts.press(try XCTUnwrap(model.toasts.queue.last).id)

        try await wait("Settings at General") { self.book.page == .general }
    }

    func testTheFactsLoadOnlyWhileTheWindowIsOpenAndEachLandingWaitsForThem() async throws {
        takeCalls()
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await model.reload()
        XCTAssertTrue(book.rows.all.isEmpty)

        model.openSettings(at: .row("cups/key.fill"))

        try await wait("the facts and the row") { self.book.page == .spotOf("cups") && self.book.target == "cups/key.fill" }
        book.closed()
        let rows = book.rows.all.count
        try script("mugs", toml: "title = 'Mugs'\n[actions.fill]\ntitle = 'Fill'", "")
        await model.spotsChanged()
        XCTAssertEqual(book.rows.all.count, rows)
    }

    func testASettingRowIsFoundInThePanelsSearchWithItsSpotAndOpensSettingsAtTheRow() async throws {
        takeCalls()
        try script("weather", toml: "title = 'Weather'\n[settings]\ncity = { type = 'text', title = 'Home city' }", "printf 'item=a\\ntitle=A\\n'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        try await wait("the rows") { self.book.searchRows.all.contains { $0.run == "weather/city" } }

        model.search("home city")

        let row = try XCTUnwrap(model.visible.first { $0.item?.run == "weather/city" })
        XCTAssertEqual(row.item?.title, "Home city")
        XCTAssertEqual(row.item?.place, "Weather")
        XCTAssertEqual(row.state.subtitle, "Settings › Weather")
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.item?.run == "weather/city" }))
        model.runSelected()
        XCTAssertTrue(model.isHubOpen)
        try await wait("Settings at the row") { self.book.page == .spotOf("weather") && self.book.target == "weather/city" }
    }

    func testThePanelsSearchLeavesOutASettingThatNoPageShows() async throws {
        takeCalls()
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("openspot.spot/updates.sh"), toml: "title = 'Updates'\n[actions.update]\ntitle = 'Update'\n[actions.skip]\ntitle = 'Skip'")
        try script("weather", toml: "title = 'Weather'", "")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        try await wait("the rows") { self.book.searchRows.all.contains { $0.run == "weather/alias" } }

        let runs = book.searchRows.all.map(\.run)

        XCTAssertTrue(runs.contains("openspot/updates/key.skip"))
        XCTAssertFalse(runs.contains("openspot/updates/alias"))
    }

    func testTheKeyRowOfTheOneActionThatASpotRunsOnItsPressIsNotInThePanelsSearch() async throws {
        takeCalls()
        try script("reset", toml: "title = 'Reset Panel Position'\n[actions.reset]\ntitle = 'Reset'\n[settings]\nnote = { type = 'text', title = 'Note' }", ":")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        try await wait("the rows") { self.book.searchRows.all.contains { $0.run == "reset/note" } }

        model.search("reset")

        XCTAssertFalse(model.visible.contains { $0.spot.id == SettingsBook.searchSpot.id && $0.item?.title == "Reset" }, "\(model.visible.map(\.id))")
    }

    func testTheSettingsSpotIsFoundByItsNameAndLendsItToTheRowsOfSettings() async throws {
        takeCalls()
        let folder = core.appendingPathComponent("openspot.spot", isDirectory: true)
        try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("settings.sh"))
        try "[scripts.settings]\nmain = 'settings.sh'\ntitle = 'Settings'\nicon = 'gearshape'\ndetail = 'Openspot'\n".write(to: folder.appendingPathComponent("spot.toml"), atomically: true, encoding: .utf8)
        try script("weather", toml: "title = 'Weather'\n[settings]\ncity = { type = 'text', title = 'Home city' }", "")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        try await wait("the rows") { self.book.searchRows.all.contains { $0.run == "weather/city" } }

        model.search("settings")

        XCTAssertTrue(model.visible.contains { $0.id == "openspot/settings" && $0.item == nil }, "\(model.visible.map(\.id))")
        XCTAssertFalse(model.visible.contains { $0.spot.id == "openspot/settings" && $0.item?.title == "Settings" })
        model.search("home city")
        XCTAssertEqual(model.visible.first { $0.item?.run == "weather/city" }?.state.subtitle, "Settings › Weather")
    }
}
