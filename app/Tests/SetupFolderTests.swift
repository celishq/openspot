import XCTest
@testable import OpenspotCore

final class SetupFolderTests: XCTestCase {
    private var folder: URL!
    private var secrets: SecretStore!

    private var config: ConfigFile {
        ConfigFile(url: folder.appendingPathComponent("config.toml"))
    }

    private var setups: SetupFolder {
        SetupFolder(config: config, secrets: secrets)
    }

    private static let work = """
    # mine
    panel-key = "option+space"
    theme = "Dracula"
    columns = 6

    [[spots]]
    id = "agenda"
    size = "large"
    panel = true
    places = { 6 = "0 2" }

    [[keys]]
    spot = "agenda"
    open = true
    key = "ctrl+a"

    [[settings]]
    spot = "agenda"
    key = "calendar"
    value = "work"

    [[stores]]
    relay = "wss://relay.example.com"
    blossom = "https://blossom.example.com"

    """

    override func setUpWithError() throws {
        folder = try temporaryFolder()
        secrets = SecretStore(file: folder.appendingPathComponent("secrets.json"))
        try Self.work.write(to: config.url, atomically: true, encoding: .utf8)
    }

    private func names() -> [String] {
        setups.scan().items.map { $0.name + ($0.isInUse ? "*" : "") }
    }

    private func spots(_ ids: String...) -> [Spot] {
        ids.map { Spot(id: $0, name: $0, url: folder.appendingPathComponent("\($0).sh")) }
    }

    private func files() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: setups.url.path)) ?? []).sorted()
    }

    func testAConfigWithNoSetupListsNone() {
        XCTAssertEqual(names(), [])
        XCTAssertNil(config.read().setupName)
    }

    func testTheFirstNewSetupCopiesTheConfigAndKeepsItAsMain() throws {
        let before = config.read()

        XCTAssertEqual(try setups.make("Work", installed: spots("agenda", "rss")).name, "Work")

        let now = config.read()
        XCTAssertEqual(names(), ["Main", "Work*"])
        XCTAssertEqual(files(), ["Main.toml"])
        XCTAssertEqual(now.settings, before.settings)
        XCTAssertEqual(now.keys, before.keys)
        XCTAssertEqual(now.theme, "Dracula")
        XCTAssertEqual(now.arrangement.size(of: "agenda"), .large)
        XCTAssertTrue(now.arrangement.names("rss"))
        XCTAssertTrue(try setups.read("Main").arrangement.names("rss"))
        XCTAssertEqual(now.faults, [])
    }

    func testAnEmptySetupKeepsOnlyWhatAllSetupsShare() throws {
        try setups.make("Personal", isEmpty: true, installed: spots("agenda"))

        let now = config.read()
        XCTAssertEqual(now.panelKey, Shortcut(text: "option+space"))
        XCTAssertEqual(now.stores.count, 1)
        XCTAssertNil(now.theme)
        XCTAssertEqual(now.panel, PanelLayout())
        XCTAssertEqual(now.arrangement.choices.map(\.id), ["agenda"])
        XCTAssertNil(now.arrangement.isOnPanel(of: "agenda"))
        XCTAssertEqual(now.keys, [])
        XCTAssertEqual(now.settings, [KeptSetting(spot: "agenda", key: "enabled", value: "false")])
        XCTAssertTrue(now.text.hasPrefix("# mine\n"), now.text)
    }

    func testASwapThereAndBackGivesTheSameConfig() throws {
        try setups.make("Work")
        try setups.make("Personal", isEmpty: true)
        try config.change { $0.set(theme: "Gruvbox") }
        XCTAssertEqual(try setups.use("work").name, "Work")
        let work = config.read()

        try setups.use("Personal")
        XCTAssertEqual(config.read().theme, "Gruvbox")
        XCTAssertEqual(files(), ["Main.toml", "Work.toml"])
        try setups.use("Work")

        XCTAssertEqual(config.read().text, work.text)
        XCTAssertEqual(files(), ["Main.toml", "Personal.toml"])
    }

    func testAChangeToASharedValueReachesEverySetup() throws {
        try setups.make("Work")
        try config.change { $0.set(Shortcut(text: "ctrl+option+j"), for: "panel-key") }

        try setups.use("Main")

        XCTAssertEqual(config.read().panelKey, Shortcut(text: "ctrl+option+j"))
    }

    func testAFileOfTheSetupInUseThatACutSwapLeftIsNoSecondSetup() throws {
        try setups.make("Work")
        try "theme = \"Old\"\n".write(to: setups.url.appendingPathComponent("Work.toml"), atomically: true, encoding: .utf8)

        XCTAssertEqual(names(), ["Main", "Work*"])
        try setups.use("Main")

        XCTAssertEqual(names(), ["Main*", "Work"])
        XCTAssertEqual(try setups.read("Work").theme, "Dracula")
    }

    func testASetupThatCannotBeReadChangesNothing() throws {
        try setups.make("Work")
        try "theme = \n".write(to: setups.url.appendingPathComponent("Main.toml"), atomically: true, encoding: .utf8)
        let before = config.read().text

        XCTAssertThrowsError(try setups.use("Main"))

        XCTAssertEqual(config.read().text, before)
        XCTAssertEqual(files(), ["Main.toml"])
    }

    func testATableThatCannotBeReadStaysWithItsSetup() throws {
        try setups.make("Work")
        try (config.read().text + "\n[[keys]]\nspot = \"agenda\"\nkey = \"nonsense\"\n").write(to: config.url, atomically: true, encoding: .utf8)

        try setups.use("Main")
        XCTAssertEqual(config.read().faults, [])
        try setups.use("Work")

        XCTAssertEqual(config.read().faults.count, 1)
    }

    func testARenameKeepsWhatASetupHolds() throws {
        try setups.make("Work")

        XCTAssertEqual(try setups.rename("Work", to: "Office"), "Office")
        XCTAssertEqual(try setups.rename("Main", to: "home"), "home")
        XCTAssertEqual(try setups.rename("home", to: "Home"), "Home")

        XCTAssertEqual(names(), ["Home", "Office*"])
        XCTAssertEqual(try setups.read("Home").theme, "Dracula")
    }

    func testADeleteTrashesASetupButNeverTheOneInUse() throws {
        try setups.make("Work")
        var trashed: [String] = []
        let trash = { (url: URL) in
            trashed.append(url.lastPathComponent)
            try FileManager.default.removeItem(at: url)
        }

        XCTAssertThrowsError(try setups.delete("Work", trash: trash))
        XCTAssertEqual(try setups.delete("main", trash: trash), "Main")

        XCTAssertEqual(trashed, ["Main.toml"])
    }

    func testTheLastSetupBecomesThePlainConfigAgain() throws {
        try secrets.keep("main-token", key: "token", of: "agenda")
        try setups.make("Work")
        try secrets.keep("work-token", key: "token", of: "agenda")
        try config.change { $0.set(theme: "Gruvbox") }

        try setups.delete("Main") { try FileManager.default.removeItem(at: $0) }

        XCTAssertEqual(names(), [])
        XCTAssertNil(config.read().setupName)
        XCTAssertFalse(config.read().text.contains("setup ="), config.read().text)
        XCTAssertEqual(config.read().theme, "Gruvbox")
        XCTAssertEqual(try secrets.read(), ["agenda": ["token": "work-token"]])
        try setups.make("Home")
        XCTAssertEqual(names(), ["Home*", "Main"])
    }

    func testASettleEndsASetupThatIsAlone() throws {
        try config.change { $0.set(setupName: "Work") }

        try setups.settle()

        XCTAssertEqual(names(), [])
        XCTAssertNil(config.read().setupName)
    }

    func testAPlainConfigNeverTakesTheFileOfAnotherMain() throws {
        try FileManager.default.createDirectory(at: setups.url, withIntermediateDirectories: true)
        try "theme = \"Old\"\n".write(to: setups.url.appendingPathComponent("Main.toml"), atomically: true, encoding: .utf8)

        try setups.make("Work")

        XCTAssertEqual(names(), ["Main", "Main 2", "Work*"])
        XCTAssertEqual(try setups.read("Main").theme, "Old")
        XCTAssertEqual(try setups.read("Main 2").theme, "Dracula")
    }

    func testANameThatIsTakenOrNoFileNameIsRefused() throws {
        try setups.make("Work")

        for name in ["work", "Main", "", "a/b", "a:b", ".hidden", "a\nb"] {
            XCTAssertThrowsError(try setups.make(name), name)
        }
        XCTAssertThrowsError(try setups.rename("Main", to: "Work"))
        XCTAssertThrowsError(try setups.use("Nowhere"))
        XCTAssertEqual(names(), ["Main", "Work*"])
    }

    func testASpotThatOnlyHidesAPlaceStaysOnWhenItsSetupComesBack() throws {
        try config.change { $0.arrangement.set(.attachment, isOn: false, of: "tab") }
        try setups.make("Work", installed: spots("agenda", "tab"))

        try setups.use("Main", installed: spots("agenda", "tab"))

        XCTAssertNil(config.read().setting("enabled", of: "tab"))
        XCTAssertEqual(config.read().arrangement.isOn(.attachment, of: "tab", over: SpotChoices()), false)
    }

    func testASpotInstalledInOneSetupIsOffInTheOthersAndOnWhenItComesBack() throws {
        try setups.make("Work", installed: spots("agenda"))

        let there = try setups.use("Main", installed: spots("agenda", "rss"))
        XCTAssertEqual(config.read().setting("enabled", of: "rss"), "false")
        XCTAssertNil(config.read().setting("enabled", of: "agenda"))
        XCTAssertEqual(there.stopped, ["rss"])
        XCTAssertEqual(there.changed, [])

        let back = try setups.use("Work", installed: spots("agenda", "rss"))
        XCTAssertNil(config.read().setting("enabled", of: "rss"))
        XCTAssertEqual(back.stopped, [])
    }

    func testASwapNamesEachSpotWhoseSettingsOrTokensDiffer() throws {
        try setups.make("Work", installed: spots("agenda", "rss", "pen"))
        try config.change { $0.set(setting: "calendar", of: "agenda", to: "home") }
        try secrets.keep("tok" + "en-of-work", key: "token", of: "rss")

        let change = try setups.use("Main", installed: spots("agenda", "rss", "pen"))

        XCTAssertEqual(change.changed, ["agenda", "rss"])
        XCTAssertEqual(change.stopped, [])
    }

    func testEachSetupKeepsItsOwnTokens() throws {
        try secrets.keep("first-token", key: "token", of: "agenda")
        try setups.make("Work")
        XCTAssertEqual(secrets.values(of: "agenda"), ["token": "first-token"])
        try secrets.keep("work-token", key: "token", of: "agenda")
        try setups.make("Empty", isEmpty: true)
        XCTAssertEqual(secrets.values(of: "agenda"), [:])

        try setups.use("Main")
        XCTAssertEqual(secrets.values(of: "agenda"), ["token": "first-token"])
        try setups.rename("Work", to: "Office")
        try setups.use("Office")
        XCTAssertEqual(secrets.values(of: "agenda"), ["token": "work-token"])

        try setups.delete("Main") { try FileManager.default.removeItem(at: $0) }
        XCTAssertEqual(secrets.values(of: "agenda", in: "Main"), [:])
        try secrets.remove { $0 == "agenda" }
        XCTAssertEqual(try secrets.read().keys.filter { $0.contains("agenda") }, [])
    }

    func testTokensOfACutSwapFollowTheSetupInUse() throws {
        try secrets.keep("main-token", key: "token", of: "agenda")
        try setups.make("Work")
        try secrets.keep("work-token", key: "token", of: "agenda")
        try Config(config.read().setup).text.write(to: setups.url.appendingPathComponent("Work.toml"), atomically: true, encoding: .utf8)
        try config.change { $0.set(setupName: "Main") }

        try setups.settle()

        XCTAssertEqual(secrets.values(of: "agenda"), ["token": "main-token"])
        XCTAssertEqual(secrets.values(of: "agenda", in: "Work"), ["token": "work-token"])
    }

    func testALineThatOpenspotCannotReadStaysWithItsSetup() throws {
        let text = Self.work.replacingOccurrences(of: "columns = 6", with: "columns = 6 # wide") + "\n[[settings]]\nspot = \"agenda\"\nkey = \"broken\"\nvalue = 3\n"
        try text.write(to: config.url, atomically: true, encoding: .utf8)

        try config.change { $0.set(setting: "calendar", of: "agenda", to: "home") }
        XCTAssertTrue(config.read().text.contains("columns = 6 # wide"))
        XCTAssertTrue(config.read().text.contains("key = \"broken\"\nvalue = 3"))

        try setups.make("Empty", isEmpty: true)
        XCTAssertFalse(config.read().text.contains("broken"))
        XCTAssertFalse(config.read().text.contains("columns"))
        try setups.use("Main")
        XCTAssertTrue(config.read().text.contains("key = \"broken\"\nvalue = 3"))
        XCTAssertEqual(config.read().panel.columns, 6)
    }

    func testARefusedSwapChangesNothing() throws {
        try setups.make("Work", installed: spots("agenda"))
        let before = config.read().text

        XCTAssertThrowsError(try setups.use("Main", installed: spots("agenda")) { _ in throw SpotError.fault("busy") })

        XCTAssertEqual(config.read().text, before)
        XCTAssertEqual(files(), ["Main.toml"])
    }

    func testARemovedSpotLeavesEachSetup() throws {
        try config.change { $0.arrangement.set(isOnPanel: true, of: "agenda") }
        try setups.make("Work", installed: spots("agenda", "rss"))

        try setups.forget { $0 == "agenda" }

        XCTAssertEqual(try setups.read("Work").arrangement.choices.map(\.id), ["rss"])
        XCTAssertEqual(try setups.read("Main").arrangement.choices.map(\.id), ["rss"])
    }

    func testTheShortcutThatSwitchesSetupsIsTheSameInEach() throws {
        try setups.make("Work", isEmpty: true)
        try config.change { $0.assign(Trigger(text: "ctrl+option+n"), to: "openspot/setups", act: .command("next")) }

        try setups.use("Main")

        XCTAssertEqual(config.read().keys.map(\.spot), ["openspot/setups", "agenda"])
        XCTAssertFalse(try setups.read("Work").keys.contains { $0.spot == "openspot/setups" })
    }
}
