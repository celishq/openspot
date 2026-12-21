import XCTest
@testable import OpenspotCore

final class SetupFolderTests: XCTestCase {
    private var folder: URL!

    private var config: ConfigFile {
        ConfigFile(url: folder.appendingPathComponent("config.toml"))
    }

    private var setups: SetupFolder {
        SetupFolder(config: config)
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
        try Self.work.write(to: config.url, atomically: true, encoding: .utf8)
    }

    private func names() -> [String] {
        setups.scan().items.map { $0.name + ($0.isInUse ? "*" : "") }
    }

    private func files() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: setups.url.path)) ?? []).sorted()
    }

    func testAConfigWithNoSetupListsNone() {
        XCTAssertEqual(names(), [])
        XCTAssertNil(config.read().setup)
    }

    func testTheFirstNewSetupCopiesTheConfigAndKeepsItAsMain() throws {
        let before = config.read()

        XCTAssertEqual(try setups.make("Work", naming: ["agenda", "rss"]), "Work")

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
        try setups.make("Personal", isEmpty: true, naming: ["agenda"])

        let now = config.read()
        XCTAssertEqual(now.panelKey, Shortcut(text: "option+space"))
        XCTAssertEqual(now.stores.count, 1)
        XCTAssertNil(now.theme)
        XCTAssertEqual(now.panel, PanelLayout())
        XCTAssertEqual(now.arrangement.choices, [])
        XCTAssertEqual(now.keys, [])
        XCTAssertEqual(now.settings, [])
        XCTAssertTrue(now.text.hasPrefix("# mine\n"), now.text)
    }

    func testASwapThereAndBackGivesTheSameConfig() throws {
        try setups.make("Work")
        try setups.make("Personal", isEmpty: true)
        try config.change { $0.set(theme: "Gruvbox") }
        XCTAssertEqual(try setups.use("work"), "Work")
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
        XCTAssertEqual(names(), ["Work*"])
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
}
