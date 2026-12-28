import XCTest
@testable import OpenspotCore

final class SettingListTests: XCTestCase {
    private struct Row: Equatable {
        let item: String
        let key: String
        let title: String
        let value: String?
        let kind: String
        let section: String
    }

    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder(named: "setting-list-\(UUID().uuidString.prefix(8))")
    }

    private var environment: [String: String] {
        ["OPENSPOT_CONFIG": folder.appendingPathComponent("config").path, "OPENSPOT_SPOTS": folder.appendingPathComponent("spots").path]
    }

    private var places: AppPlaces {
        .test(environment)
    }

    private func answer(_ arguments: [String], mac: Mac = Mac(), app: (any RunningApp)? = nil) async throws -> CommandAnswer {
        let call = try XCTUnwrap(CommandLineCall(arguments: arguments, environment: environment))
        let work = try XCTUnwrap(CommandAPI(mac: mac, places: places, app: app).work(for: call, request: .test(arguments, in: environment)))
        return await work()
    }

    private func rows(_ arguments: [String], mac: Mac = Mac(), app: (any RunningApp)? = nil) async throws -> [Row] {
        let answer = try await answer(["setting", "list"] + arguments, mac: mac, app: app)
        XCTAssertEqual(answer.code, 0, answer.errors)
        return TextBlock.blocks(in: answer.output).map { block in
            Row(item: block.value("item") ?? "", key: block.value("key") ?? "", title: block.value("title") ?? "", value: block.value("value"), kind: block.value("kind") ?? "", section: block.value("section") ?? "")
        }
    }

    private func writeWeather() throws {
        let toml = "title = 'Weather'\nplaces = ['card', 'menubar']\n\(TestSpot.sheet)\n[actions.refresh]\ntitle = 'Refresh'\n[settings]\ncity = { type = 'text', title = 'City' }\ntoken = { type = 'secret', title = 'Token' }"
        try TestSpot(toml: toml, body: "echo").write(to: folder.appendingPathComponent("spots").spotFile("weather"))
        try places.config.change {
            $0.assign(Trigger(text: "ctrl+option+w"), to: "weather", act: .open)
            $0.set(setting: "city", of: "weather", to: "Paris")
        }
        try places.secrets.keep("MARKER-7f3c", key: "token", of: "weather")
    }

    private var weather: [Row] {
        [
            Row(item: "weather/city", key: "city", title: "City", value: "Paris", kind: "field", section: "spot"),
            Row(item: "weather/token", key: "token", title: "Token", value: "set", kind: "secret", section: "spot"),
            Row(item: "weather/open", key: "open", title: "Open", value: "ctrl+option+w", kind: "key", section: "spot"),
            Row(item: "weather/key.refresh", key: "key.refresh", title: "Refresh", value: nil, kind: "key", section: "spot"),
            Row(item: "weather/float", key: "float", title: "Open at the pointer", value: nil, kind: "key", section: "spot"),
            Row(item: "weather/openspot.desktop", key: "openspot.desktop", title: "Show on the desktop", value: "false", kind: "toggle", section: "spot"),
            Row(item: "weather/search", key: "search", title: "Show in the search", value: "true", kind: "toggle", section: "spot"),
            Row(item: "weather/menubar", key: "menubar", title: "Show in the menu bar", value: "false", kind: "toggle", section: "spot"),
            Row(item: "weather/alias", key: "alias", title: "Alias", value: nil, kind: "field", section: "spot")
        ]
    }

    func testTheRowsOfASpotAreTheRowsOfItsSettingsSheetAndHideTheSecret() async throws {
        try writeWeather()

        let answer = try await answer(["setting", "list", "--spot", "weather"])

        let rows = try await rows(["--spot", "weather"])

        XCTAssertFalse(answer.output.contains("MARKER"), answer.output)
        XCTAssertEqual(rows, weather)
        XCTAssertEqual(Set(TextBlock.blocks(in: answer.output).map { $0.value("name") }), ["Weather"])
    }

    func testTheRowsOfTheAppAreItsKeysItsRestoreTimeItsMacChoicesItsThemeAndItsRegistries() async throws {
        try places.config.change {
            $0.set(Shortcut(text: "option+space") ?? .standard, for: "panel-key")
            $0.set(theme: ThemeFolder.builtInName)
        }
        let app = FakeRunningApp()
        await app.offerSlowMotion()
        let mac = Mac(login: { LoginItem(isOn: { true }, set: { _ in }) })

        let rows = try await rows(["--spot", "openspot"], mac: mac, app: app)
        let names = try await answer(["setting", "list", "--spot", "openspot"], mac: mac, app: app).output

        XCTAssertEqual(Set(TextBlock.blocks(in: names).map { $0.value("name") }), ["Openspot"])
        XCTAssertEqual(rows, [
            Row(item: "openspot/panel-key", key: "panel-key", title: "Open Openspot", value: "option+space", kind: "key", section: "keyboard"),
            Row(item: "openspot/fix-key", key: "fix-key", title: "Open a fix", value: "cmd+option+o", kind: "key", section: "keyboard"),
            Row(item: "openspot/login", key: "login", title: "Open at login", value: "true", kind: "toggle", section: "general"),
            Row(item: "openspot/auto-update", key: "auto-update", title: "Update automatically", value: "true", kind: "toggle", section: "general"),
            Row(item: "openspot/restore-within", key: "restore-within", title: "Keep your place", value: "90 seconds", kind: "choice", section: "general"),
            Row(item: "openspot/undo-within", key: "undo-within", title: "Time to undo", value: "5 seconds", kind: "choice", section: "general"),
            Row(item: "openspot/sound", key: "sound", title: "Sound", value: "Glass", kind: "sound", section: "notifications"),
            Row(item: "openspot/sound-repeat", key: "sound-repeat", title: "Repeat", value: "Once", kind: "choice", section: "notifications"),
            Row(item: "openspot/slow", key: "slow", title: "Slow motion", value: "false", kind: "toggle", section: "general"),
            Row(item: "openspot/agent-access", key: "agent-access", title: "Let your agents make and change spots", value: "false", kind: "toggle", section: "agents"),
            Row(item: "openspot/theme", key: "theme", title: "Theme", value: ThemeFolder.builtInName, kind: "choice", section: "look"),
            Row(item: "openspot/registries", key: "registries", title: "Handle registries", value: nil, kind: "list", section: "developer"),
            Row(item: "openspot/stores", key: "stores", title: "Stores", value: nil, kind: "list", section: "developer"),
            Row(item: "openspot/channels-server", key: "channels-server", title: "Channels", value: nil, kind: "field", section: "developer")
        ])
    }

    func testTheWholeListHoldsTheAppAndEachSpotAndNoCarefulRow() async throws {
        try writeWeather()

        let rows = try await rows([])

        XCTAssertEqual(rows.filter { $0.item.hasPrefix("weather/") }, weather)
        XCTAssertEqual(rows.prefix(2).map(\.item), ["openspot/panel-key", "openspot/fix-key"])
        XCTAssertFalse(rows.contains { $0.key == "careful" })
        XCTAssertEqual(Set(rows.map(\.item)).count, rows.count)
    }

    func testTheListPrintsJSON() async throws {
        try writeWeather()

        let answer = try await answer(["setting", "list", "--spot", "weather", "--json"])
        let records = try JSONSerialization.jsonObject(with: Data(answer.output.utf8)) as? [[String: String]]

        XCTAssertEqual(records?.map { $0["item"] }, weather.map(\.item))
        XCTAssertEqual(records?.first { $0["key"] == "token" }?["value"], "set")
    }

    func testASpotThatCannotShowInTheMenuBarHasNoMenuBarOrWindowRow() throws {
        let file = ConfigFile(url: folder.appendingPathComponent("config.toml"))
        let settings = SpotRows(spot: "notes", fields: [], places: [], keys: [], defaults: SpotChoices(), name: "")

        XCTAssertEqual(settings.rows(in: file.read(), secrets: [:]), [])
    }

    func testTheSearchRowFollowsTheShippedDefaultsUntilThePersonChoosesAgain() throws {
        let file = ConfigFile(url: folder.appendingPathComponent("config.toml"))
        let defaults = SpotChoices(choices: [SpotChoices.Choice(id: "calc", isInSearch: false)])
        let settings = SpotRows(spot: "calc", fields: [], places: [.search], keys: [], defaults: defaults, name: "")
        try "[[spots]]\nid = \"calc\"\nsearch = true\n".write(to: folder.appendingPathComponent("chosen.toml"), atomically: true, encoding: .utf8)

        XCTAssertEqual(settings.rows(in: file.read(), secrets: [:]).first { $0.key == "search" }?.value, "false")
        XCTAssertEqual(settings.rows(in: ConfigFile(url: folder.appendingPathComponent("chosen.toml")).read(), secrets: [:]).first { $0.key == "search" }?.value, "true")
    }

    func testEachKeyOfTheListIsOneThatSettingSetTakes() async throws {
        try writeWeather()

        let menuBar = try await answer(["setting", "set", "--spot", "weather", "menubar", "true"])
        let theme = try await answer(["setting", "set", "--spot", "openspot", "theme", ThemeFolder.builtInName], mac: Mac(theme: Repo.theme))

        let rows = try await rows(["--spot", "weather"])

        XCTAssertEqual([menuBar.code, theme.code], [0, 0], menuBar.errors + theme.errors)
        XCTAssertEqual(rows.first { $0.key == "menubar" }?.value, "true")
        XCTAssertEqual(places.config.read().theme, ThemeFolder.builtInName)
        XCTAssertNil(places.config.read().setting("menubar", of: "weather"))
    }

    func testASpotThatAnswersSearchesHasASearchRowThatTurnsItOut() async throws {
        try TestSpot(toml: "title = 'Calc'\nplaces = []\n[on]\nsearch = true", body: "echo").write(to: folder.appendingPathComponent("spots").spotFile("calc"))

        let before = try await rows(["--spot", "calc"])
        let off = try await answer(["setting", "set", "--spot", "calc", "search", "false"])
        let after = try await rows(["--spot", "calc"])

        XCTAssertEqual(before.first { $0.key == "search" }?.value, "true")
        XCTAssertEqual(off.code, 0, off.errors)
        XCTAssertEqual(after.first { $0.key == "search" }?.value, "false")
        XCTAssertEqual(places.config.read().arrangement.isInSearch(of: "calc"), false)
    }

    func testSettingSetRefusesAPlaceThatTheSpotDoesNotName() async throws {
        try TestSpot(toml: "title = 'Notes'\n[actions.left]\ntitle = 'Left'", body: "echo").write(to: folder.appendingPathComponent("spots").spotFile("notes"))

        let menuBar = try await answer(["setting", "set", "--spot", "notes", "menubar", "true"])

        XCTAssertEqual(menuBar.code, 1)
        XCTAssertEqual(menuBar.errors, "notes does not name \"menubar\" in its places, so it cannot show in the menu bar.\n")
        XCTAssertEqual(places.config.read().arrangement.isOn(.menuBar, of: "notes", over: SpotChoices()), false)
    }

    func testATextThatIsTheSavedOneIsNoDraft() {
        func row(_ value: String?) -> SettingRow {
            SettingRow(spot: "notes", name: "Notes", key: "alias", title: "Alias", value: value, kind: .field, section: nil, icon: "gear")
        }

        XCTAssertNil(row(nil).draft(""))
        XCTAssertNil(row("n").draft("n"))
        XCTAssertEqual(row("n").draft(""), "")
        XCTAssertEqual(row(nil).draft("n"), "n")
    }

    func testAnUnknownSpotFails() async throws {
        let answer = try await answer(["setting", "list", "--spot", "gone"])

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.output, "")
    }

    func testTheListOfItsOwnFolderNeedsNoUse() {
        XCTAssertNil(SpotUseCall(arguments: ["setting", "list", "--spot", "openspot"], of: "openspot/settings"))
        XCTAssertEqual(SpotUseCall(arguments: ["setting", "list", "--spot", "openspot"], of: "notes")?.use, .spots)
        XCTAssertEqual(SpotUseCall(arguments: ["setting", "list"], of: "openspot/settings")?.use, .spots)
    }

    func testAChoiceWithPicturesGivesTheFileOfEachOption() throws {
        let manifest = try Manifest(text: "[settings]\nlook = { type = 'choice', options = ['Paper', 'Ink/Wash'], default = 'Paper', pictures = 'looks' }", folder: "/spots")
        var settings = SpotRows(spot: "notes", fields: manifest.settings, places: [], keys: [], defaults: SpotChoices(), name: "")
        settings.folder = URL(fileURLWithPath: "/spots/notes.spot", isDirectory: true)
        let row = try XCTUnwrap(settings.rows(in: Config(), secrets: [:]).first { $0.key == "look" })

        XCTAssertEqual(row.picture(of: "Paper")?.path, "/spots/notes.spot/looks/Paper.jpg")
        XCTAssertEqual(row.picture(of: "Ink/Wash")?.path, "/spots/notes.spot/looks/Ink-Wash.jpg")
    }

    func testAPictureInTheDarkIsItsDarkOneWhenThereIsOne() throws {
        let folder = try temporaryFolder()
        let paper = PictureFile(path: folder.appendingPathComponent("Paper.jpg").path), ink = PictureFile(path: folder.appendingPathComponent("Ink.jpg").path)
        for name in ["Paper.jpg", "Paper.dark.jpg", "Ink.jpg"] { try Data([1]).write(to: folder.appendingPathComponent(name)) }

        XCTAssertEqual(paper.find(isDark: true).path, folder.appendingPathComponent("Paper.dark.jpg").path)
        XCTAssertEqual(paper.find(isDark: false).path, paper.path)
        XCTAssertEqual(ink.find(isDark: true).path, ink.path)
    }

    func testPicturesTakeAFolderOfTheSpotAndOnlyOnAChoice() {
        for setting in ["{ type = 'text', pictures = 'looks' }", "{ type = 'choice', options = ['A'], pictures = '../looks' }", "{ type = 'choice', options = ['A'], pictures = '/looks' }"] {
            XCTAssertThrowsError(try Manifest.test("[settings]\nlook = \(setting)", main: "notes.sh"), setting)
        }
    }
}
