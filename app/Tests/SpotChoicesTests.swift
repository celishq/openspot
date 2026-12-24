import XCTest
@testable import OpenspotCore

final class SpotChoicesTests: XCTestCase {
    private func commands(_ ids: String...) -> [Spot] {
        ids.map { Spot(id: $0, name: $0, url: URL(fileURLWithPath: "/bin/true")) }
    }

    private func choice(_ id: String, size: SpotSize? = nil, isOnPanel: Bool? = nil) -> SpotChoices.Choice {
        SpotChoices.Choice(id: id, size: size, isOnPanel: isOnPanel)
    }

    func testAChoiceOfSizeAloneMovesNothing() {
        let arrangement = SpotChoices(choices: [choice("b", size: .small)])

        XCTAssertEqual(arrangement.ordered(commands("a", "b", "c")).map(\.id), ["a", "b", "c"])
        XCTAssertEqual(arrangement.size(of: "b"), .small)
        XCTAssertNil(arrangement.size(of: "a"))
    }

    func testListedSpotsTakeTheOrderOfTheFile() {
        let arrangement = SpotChoices(choices: [choice("c"), choice("a")])

        XCTAssertEqual(arrangement.ordered(commands("a", "b", "c")).map(\.id), ["c", "b", "a"])
    }

    func testASpotThatIsGoneIsKeptAndLeftOut() {
        var arrangement = SpotChoices(choices: [choice("gone", size: .small), choice("a")])

        arrangement.arrange(["b", "a"])

        XCTAssertEqual(arrangement.ordered(commands("a", "b")).map(\.id), ["b", "a"])
        XCTAssertEqual(arrangement.size(of: "gone"), .small)
    }

    func testAChoiceKeepsItsPlaceWhenItChanges() {
        var arrangement = SpotChoices()
        arrangement.arrange(["b", "a"])

        arrangement.set(size: .square, of: "a")
        arrangement.set(isOnPanel: false, of: "b")

        XCTAssertEqual(arrangement.choices, [choice("b", isOnPanel: false), choice("a", size: .square)])
    }

    func testTheConfigReadsTheChoices() {
        let config = Config(text: """
        panel-key = "cmd+k"

        [[spots]]
        id = "apps"
        size = "small"

        [[spots]]
        id = "files"
        panel = false
        search = false
        """)

        XCTAssertEqual(config.faults, [])
        XCTAssertEqual(config.arrangement.choices, [
            choice("apps", size: .small),
            SpotChoices.Choice(id: "files", isOnPanel: false, isInSearch: false)
        ])
        XCTAssertEqual(config.arrangement.isInSearch(of: "files"), false)
        XCTAssertTrue(config.text.contains("search = false"))
    }

    func testASpotKeptOutOfSearchIsReadAndKeptThroughAWrite() throws {
        let file = ConfigFile(url: try temporaryFolder().appendingPathComponent("config.toml"))
        try "[[spots]]\nid = \"icon\"\nsearch = false\n".write(to: file.url, atomically: true, encoding: .utf8)

        var arrangement = file.read().arrangement
        XCTAssertEqual(file.read().faults, [])
        XCTAssertEqual(arrangement.isInSearch(of: "icon"), false)
        XCTAssertNil(arrangement.isInSearch(of: "apps"))
        arrangement.set(size: .large, of: "icon")
        try file.write(arrangement)

        XCTAssertEqual(file.read().arrangement.isInSearch(of: "icon"), false)
    }

    func testASpotWithItsItemsKeptOutOfSearchIsReadAndKeptThroughAWrite() throws {
        let file = ConfigFile(url: try temporaryFolder().appendingPathComponent("config.toml"))
        try "[[spots]]\nid = \"emoji\"\nsearch-items = false\n".write(to: file.url, atomically: true, encoding: .utf8)

        var arrangement = file.read().arrangement
        XCTAssertEqual(file.read().faults, [])
        XCTAssertTrue(arrangement.isInSearch(of: "emoji", over: SpotChoices()))
        XCTAssertEqual(arrangement.isOn(.searchItems, of: "emoji", over: SpotChoices()), false)
        XCTAssertEqual(arrangement.isOn(.searchItems, of: "apps", over: SpotChoices()), true)
        arrangement.set(size: .large, of: "emoji")
        try file.write(arrangement)

        XCTAssertEqual(file.read().arrangement.isOn(.searchItems, of: "emoji", over: SpotChoices()), false)
    }

    func testTheDefaultsKeepTheIconAndTheWelcomeOutOfSearch() throws {
        let defaults = Config(text: try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("defaults.toml"), encoding: .utf8))

        XCTAssertEqual(defaults.arrangement.isInSearch(of: "openspot/icon"), false)
        XCTAssertEqual(defaults.arrangement.isInSearch(of: "openspot/welcome"), false)
        XCTAssertNil(defaults.arrangement.isInSearch(of: "openspot/quit"))
    }

    func testAnOldLetterIsNoFaultAndAWriteDropsIt() throws {
        let folder = try temporaryFolder()
        let file = ConfigFile(url: folder.appendingPathComponent("config.toml"))
        try "[[spots]]\nid = \"apps\"\nletter = \"a\"\nsize = \"small\"\n".write(to: file.url, atomically: true, encoding: .utf8)

        var arrangement = file.read().arrangement
        XCTAssertEqual(file.read().faults, [])
        arrangement.set(size: .large, of: "apps")
        try file.write(arrangement)

        XCTAssertFalse(try String(contentsOf: file.url, encoding: .utf8).contains("letter"))
        XCTAssertEqual(file.read().arrangement.choices, [choice("apps", size: .large)])
    }

    func testAnOldWindowIsNoFaultAndAWriteDropsIt() throws {
        let folder = try temporaryFolder()
        let file = ConfigFile(url: folder.appendingPathComponent("config.toml"))
        try "[[spots]]\nid = \"apps\"\nwindow = true\nsize = \"small\"\n\n[[spots]]\nid = \"notes\"\nwindow = \"true\"\n".write(to: file.url, atomically: true, encoding: .utf8)

        var arrangement = file.read().arrangement
        XCTAssertEqual(file.read().faults, [])
        XCTAssertEqual(arrangement.choices, [choice("apps", size: .small), choice("notes")])
        arrangement.set(size: .large, of: "apps")
        try file.write(arrangement)

        XCTAssertFalse(try String(contentsOf: file.url, encoding: .utf8).contains("window"))
    }

    func testTheConfigKeepsTheSpotsThatThePersonPutInTheMenuBar() throws {
        let folder = try temporaryFolder()
        let file = ConfigFile(url: folder.appendingPathComponent("config.toml"))
        try file.write(SpotChoices(choices: [choice("apps", size: .small)]))

        try file.showInMenuBar("cups", true)
        try file.showInMenuBar("pulls", true)
        try file.showInMenuBar("pulls", false)

        let config = file.read()
        XCTAssertEqual(config.faults, [])
        XCTAssertEqual(config.arrangement.isOn(.menuBar, of: "cups", over: SpotChoices()), true)
        XCTAssertEqual(config.arrangement.size(of: "apps"), .small)
        XCTAssertEqual(Config(text: "[[spots]]\nid = \"cups\"\ntray = true\n").arrangement.isOn(.menuBar, of: "cups", over: SpotChoices()), true)
    }

    func testAFileOfTheOldNamesKeepsWhereEachSpotShowsAndIsWrittenInTheNewOnes() {
        let old = Config(text: """
        [[spots]]
        id = "cups"
        tray = true

        [[settings]]
        spot = "tab"
        key = "attachment"
        value = "false"

        [[settings]]
        spot = "cups"
        key = "menu"
        value = "false"

        [[settings]]
        spot = "cups"
        key = "city"
        value = "Kyiv"
        """)
        let new = Config(text: old.text)

        for config in [old, new] {
            XCTAssertEqual(config.faults, [])
            XCTAssertEqual(config.arrangement.isOn(.menuBar, of: "cups", over: SpotChoices()), true)
            XCTAssertEqual(config.arrangement.isOn(.attachment, of: "tab", over: SpotChoices()), false)
            XCTAssertEqual(config.arrangement.isOn(.attachment, of: "cups", over: SpotChoices()), true)
            XCTAssertEqual(config.arrangement.isOn(.menu, of: "cups", over: SpotChoices()), false)
            XCTAssertEqual(config.settings.map(\.key), ["city"])
        }
        XCTAssertFalse(old.text.contains("tray"))
    }

    func testASpotThatOnlyHidesAPlaceIsKnownButItsCardIsNotNamed() {
        var choices = SpotChoices()
        choices.set(.attachment, isOn: false, of: "tab")
        XCTAssertTrue(choices.names("tab"))
        XCTAssertFalse(choices.namesCard(of: "tab"))

        choices.set(isOnPanel: true, of: "tab")
        XCTAssertTrue(choices.namesCard(of: "tab"))
    }

    func testTheConfigReportsWhatItCannotUseAndKeepsTheRest() {
        let config = Config(text: """
        [[spots]]
        size = "small"

        [[spots]]
        id = "a"
        size = "huge"
        color = "red"

        [[spots]]
        id = "b"
        size = "wide"
        """)

        XCTAssertEqual(config.arrangement.choices, [choice("a"), choice("b", size: .wide)])
        XCTAssertEqual(config.faults, [
            "config.toml: a spot needs an id.",
            "config.toml: a cannot use the size huge.",
            "config.toml: color is not a setting of a spot."
        ])
    }

    func testAFileKeepsItsKeyAndItsChoicesThroughEachWrite() throws {
        let folder = try temporaryFolder()
        let file = ConfigFile(url: folder.appendingPathComponent("config.toml"))
        let arrangement = SpotChoices(choices: [choice("b", size: .large, isOnPanel: false), choice("a")])

        try file.set("panel-key", to: "cmd+k")
        try file.write(arrangement)
        try file.set("panel-key", to: "cmd+j")
        try file.write(SpotChoices(choices: arrangement.choices.reversed()))

        let config = file.read()
        XCTAssertEqual(config.faults, [])
        XCTAssertEqual(config.panelKey, Shortcut(text: "cmd+j"))
        XCTAssertEqual(config.arrangement.choices, arrangement.choices.reversed())
    }

    func testAKeyOfThePanelOpensTheSpotOfThePersonsChoiceOrElseOfTheDefaults() throws {
        let n = ActionKey(name: "n", isCommand: true)
        let defaults = Config(text: "[[spots]]\nid = \"new\"\nkey = \"cmd+n\"\n\n[[spots]]\nid = \"set\"\nkey = \"cmd+,\"\n").arrangement
        let mine = Config(text: "[[spots]]\nid = \"mine\"\nkey = \"cmd+n\"\n").arrangement
        let moved = Config(text: "[[spots]]\nid = \"new\"\nkey = \"cmd+j\"\n").arrangement

        XCTAssertEqual(SpotChoices().spot(openedBy: n, over: defaults), "new")
        XCTAssertEqual(SpotChoices().spot(openedBy: ActionKey(name: ",", isCommand: true), over: defaults), "set")
        XCTAssertEqual(mine.spot(openedBy: n, over: defaults), "mine")
        XCTAssertNil(moved.spot(openedBy: n, over: defaults))
        XCTAssertNil(SpotChoices().spot(openedBy: ActionKey(name: "m", isCommand: true), over: defaults))
        XCTAssertEqual(Config(text: "[[spots]]\nid = \"a\"\nkey = \"cmd+space+\"\n").faults, ["config.toml: a cannot use the key cmd+space+."])
        var config = Config()
        config.arrangement = mine
        XCTAssertTrue(config.text.contains("key = \"cmd+n\""))
    }

    func testAShippedDefaultCountsForTheMenuBarAsItDoesInSettings() {
        let on = Config(text: "[[spots]]\nid = \"cups\"\ntray = true\n").arrangement
        let off = Config(text: "[[spots]]\nid = \"cups\"\ntray = false\n").arrangement
        let none = SpotChoices()

        XCTAssertTrue(none.isInMenuBar("cups", over: on, unchosen: false))
        XCTAssertFalse(off.isInMenuBar("cups", over: on, unchosen: true))
        XCTAssertTrue(none.isInMenuBar("cups", over: none, unchosen: true))
        XCTAssertFalse(none.isInMenuBar("cups", over: none, unchosen: false))
    }
}
