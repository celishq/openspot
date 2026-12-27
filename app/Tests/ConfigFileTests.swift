import XCTest
@testable import OpenspotCore

final class ConfigFileTests: XCTestCase {
    private var folder: URL!

    private var file: ConfigFile {
        ConfigFile.standard(environment: ["OPENSPOT_CONFIG": folder.path], home: URL(fileURLWithPath: "/home"))
    }

    override func setUpWithError() throws {
        folder = try temporaryFolder().appendingPathComponent("config")
    }

    private func write(_ text: String) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try text.write(to: file.url, atomically: true, encoding: .utf8)
    }

    func testTheFileIsInTheConfigFolder() {
        XCTAssertEqual(ConfigFile.standard(environment: [:], home: URL(fileURLWithPath: "/home")).url.path, "/home/.config/openspot/config.toml")
        XCTAssertEqual(file.url.path, folder.appendingPathComponent("config.toml").path)
    }

    func testNoFileGivesTheStandardKey() {
        XCTAssertEqual(file.read(), Config(text: ""))
        XCTAssertEqual(file.read().panelKey, .standard)
        XCTAssertEqual(file.read().faults, [])
    }

    func testReadsTheKey() throws {
        try write("# mine\npanel-key = \"option+space\"\n")

        XCTAssertEqual(file.read().panelKey, Shortcut(text: "option+space"))
        XCTAssertEqual(file.read().faults, [])
    }

    func testTheFixKeyIsCommandOptionOUntilTheFileNamesAnother() {
        XCTAssertEqual(Config(text: "").fixKey, Shortcut(text: "cmd+option+o"))
        XCTAssertEqual(Config(text: "fix-key = \"ctrl+option+f\"\n").fixKey, Shortcut(text: "ctrl+option+f"))
        XCTAssertNil(Config(text: "fix-key = \"f\"\n").fixKey)
        XCTAssertEqual(Config(text: "fix-key = \"f\"\n").faults.count, 1)
    }

    func testThePanelHasFourColumnsUntilTheFileAsksForSixOrEight() {
        XCTAssertEqual(Config(text: "").panel, PanelLayout(columns: 4))
        XCTAssertEqual(Config(text: "columns = 8\n").panel, PanelLayout(columns: 8))
        XCTAssertEqual(Config(text: "columns = 5\n").faults, ["config.toml: columns is 4, 6 or 8."])
        XCTAssertEqual(Config(text: "left_panel = true\n").faults, [])
    }

    func testTheKeysOfTheOldSidePanelsGoAtTheNextWrite() {
        var config = Config(text: "left_panel = true\nright_panel = false\ncareful = true\n\n[[spots]]\nid = \"a\"\nside = \"left\"\n")
        config.set(columns: 6)
        XCTAssertEqual(config.text, "careful = true\ncolumns = 6\n\n[[spots]]\nid = \"a\"\n")
    }

    func testASpotKeepsItsCellForEachWidth() throws {
        var arrangement = SpotChoices()
        arrangement.set(cell: PanelCell(row: 2, column: 3), of: "a", columns: 4)
        arrangement.set(cell: PanelCell(row: 0, column: 7), of: "a", columns: 8)
        try file.write(arrangement)

        XCTAssertEqual(file.read().arrangement.cells(of: "a"), [4: PanelCell(row: 2, column: 3), 8: PanelCell(row: 0, column: 7)])
        XCTAssertNil(file.read().arrangement.cells(of: "b"))
        XCTAssertEqual(Config(text: "[[spots]]\nid = \"a\"\nside = \"left\"\n").faults, [])
        XCTAssertEqual(Config(text: "[[spots]]\nid = \"a\"\nplaces = { 4 = \"up\" }\n").faults.count, 1)
    }

    func testTheBrowsersOfTheFileAddToTheBuiltInOnesAndMayChangeTheFamilyOfOne() {
        let config = Config(text: "[browsers]\n\"company.thebrowser.dia\" = \"chromium\"\n\"com.kagi.kagimacOS\" = \"safari\"\n\"com.google.Chrome\" = \"safari\"\n")

        XCTAssertEqual(config.faults, [])
        XCTAssertEqual(config.browsers.map(\.bundleID), Config(text: "").browsers.map(\.bundleID) + ["company.thebrowser.dia", "com.kagi.kagimacOS"])
        XCTAssertEqual(config.browsers.first { $0.bundleID == "com.google.Chrome" }?.family, .safari)
        XCTAssertEqual(config.browsers.first { $0.bundleID == "com.google.Chrome" }?.name, "Google Chrome")
        XCTAssertEqual(config.browsers.first { $0.bundleID == "company.thebrowser.dia" }?.family, .chromium)
    }

    func testABrowserOfAnUnknownFamilyIsAFaultAndTheOthersStillLoad() {
        let config = Config(text: "[browsers]\n\"org.mozilla.firefox\" = \"gecko\"\n\"company.thebrowser.dia\" = \"chromium\"\n")

        XCTAssertEqual(config.faults, ["config.toml: the browser org.mozilla.firefox is \"chromium\" or \"safari\"."])
        XCTAssertEqual(config.browsers.last?.bundleID, "company.thebrowser.dia")
    }

    func testTheDefaultStoreIsTheStoreTableMarkedDefaultAndAChangeKeepsIt() throws {
        let disk = FakeDisk(text: "[[stores]]\nrelay = \"ws://localhost:8787\"\nblossom = \"http://localhost:8788\"\ndefault = true\n")
        let file = ConfigFile(url: file.url, disk: disk)
        let local = StoreAddress(relay: "ws://localhost:8787", blossom: "http://localhost:8788")

        let read = file.read()
        try file.change { $0.set(theme: "Dawn") }
        let written = Config(text: disk.text ?? "")

        XCTAssertEqual(read.defaultStore, local)
        XCTAssertEqual(read.stores, [])
        XCTAssertEqual(written.defaultStore, local)
        XCTAssertEqual(Config(text: "[store]\nrelay = \"ws://localhost:8787\"\n").faults, ["config.toml: store is not a setting."])
    }

    func testAStoreOfARelayAndABlossomLoadsAndAChangeKeepsTheList() throws {
        let disk = FakeDisk(text: "[[stores]]\nrelay = \"wss://relay.test\"\nblossom = \"https://blobs.test\"\n\n[[stores]]\nrelay = \"blossom.test\"\n")
        let file = ConfigFile(url: file.url, disk: disk)
        let second = StoreAddress(relay: "ws://localhost:8787", blossom: "http://localhost:8788")

        let read = file.read()
        try file.change { $0.set(.stores($0.stores + [second])) }

        XCTAssertEqual(read.stores, [StoreAddress(relay: "wss://relay.test", blossom: "https://blobs.test")])
        XCTAssertEqual(read.faults, ["config.toml: a store needs a relay, such as \"wss://relay.example.com\", and a blossom, such as \"https://blossom.example.com\"."])
        XCTAssertEqual(Config(text: disk.text ?? "").stores, [StoreAddress(relay: "wss://relay.test", blossom: "https://blobs.test"), second])
    }

    func testTheRegistriesTheStoresAndTheChannelsServerOfAConfigOfMainLoadAndAnotherChangeKeepsThem() throws {
        let text = "registries = [\"example.com\"]\nchannels-server = \"api.example.com\"\n\n[[stores]]\nrelay = \"ws://localhost:8787\"\nblossom = \"http://localhost:8788\"\ndefault = true\n\n[[stores]]\nrelay = \"wss://relay.test\"\nblossom = \"https://blobs.test\"\n"
        let disk = FakeDisk(text: text)
        let file = ConfigFile(url: file.url, disk: disk)

        let read = file.read()
        try file.change { $0.set(theme: "Dawn") }
        let written = Config(text: disk.text ?? "")

        XCTAssertEqual(read.faults, [])
        XCTAssertEqual([read.registries, written.registries], [["example.com"], ["example.com"]])
        XCTAssertEqual([read.channelsServer, written.channelsServer], ["https://api.example.com", "https://api.example.com"])
        XCTAssertEqual(written.defaultStore, StoreAddress(relay: "ws://localhost:8787", blossom: "http://localhost:8788"))
        XCTAssertEqual(written.stores, [StoreAddress(relay: "wss://relay.test", blossom: "https://blobs.test")])
    }

    func testTheChannelsServerIsKeptWithItsSchemeAndRemovedWithNoAddress() throws {
        let disk = FakeDisk(text: "")
        let file = ConfigFile(url: file.url, disk: disk)

        try file.change { $0.set(.channelsServer("http://localhost:8792")) }
        let kept = Config(text: disk.text ?? "").channelsServer
        try file.change { $0.set(.channelsServer(nil)) }

        XCTAssertEqual(kept, "http://localhost:8792")
        XCTAssertEqual(Config(text: disk.text ?? "").channelsServer, nil)
        XCTAssertEqual(Config(text: "channels-server = \"http://example.com\"\n").faults, ["config.toml: channels-server is an https address, or an http address on localhost, such as \"https://api.example.com\"."])
    }

    func testEachAppSettingOfTheFileIsReadAndASettingOfTheMacIsNot() {
        let text = "panel-key = \"cmd+k\"\nfix-key = \"cmd+j\"\ntheme = \"Dusk\"\nrestore-within = \"1 hour\"\nundo-within = \"5 seconds\"\nregistries = [\"openspot.sh\"]\nslow = true\n"
        let config = Config(text: text)

        XCTAssertEqual([config.panelKey, config.fixKey], [Shortcut(text: "cmd+k"), Shortcut(text: "cmd+j")])
        XCTAssertEqual([config.theme, config.restoreWithin, config.undoWithin], ["Dusk", "1 hour", "5 seconds"])
        XCTAssertEqual(config.registries, ["openspot.sh"])
        XCTAssertEqual(config.faults, ["config.toml: slow is not a setting."])
    }

    func testAPanelKeyItCannotReadGivesNoKeyAndAFault() {
        let cases: [(text: String, faults: [String])] = [
            ("panel-key = \"k\"\n", ["config.toml: panel-key cannot use k. Hold cmd, ctrl or option with a letter, a digit, a sign, an arrow, space, return or tab."]),
            ("panel-key\n", ["config.toml: line 1: expected a key and a value"])
        ]

        for config in cases {
            XCTAssertNil(Config(text: config.text).panelKey, config.text)
            XCTAssertEqual(Config(text: config.text).faults, config.faults, config.text)
        }
        XCTAssertNil(Config(text: "panel-key = 1\n").panelKey)
        XCTAssertEqual(Config(text: "panel-key = 1\n").faults.count, 1)
    }

    func testABadThemeOrRegistriesIsAFault() {
        XCTAssertEqual(Config(text: "theme = 1\nregistries = 2\n").faults, [
            "config.toml: theme is the name of a theme, such as \"Openspot\".",
            "config.toml: registries is a list of domains, such as [\"openspot.sh\"]."
        ])
    }

    func testSettingAKeyChangesOnlyItsLine() throws {
        try write("# mine\n\npanel-key = \"cmd+k\"\n# end\n")

        try file.set("panel-key", to: "ctrl+k")

        XCTAssertEqual(try String(contentsOf: file.url, encoding: .utf8), "# mine\n\npanel-key = \"ctrl+k\"\n# end\n")
    }

    func testSettingAKeyAddsItsLineAndMakesTheFile() throws {
        try file.set("panel-key", to: "ctrl+k")

        XCTAssertEqual(try String(contentsOf: file.url, encoding: .utf8), "panel-key = \"ctrl+k\"\n")

        try write("# mine")
        try file.set("panel-key", to: "ctrl+j")

        XCTAssertEqual(try String(contentsOf: file.url, encoding: .utf8), "# mine\npanel-key = \"ctrl+j\"\n")
    }

    func testASettingIsKeptForItsSpotAndRemovedWithNoValue() throws {
        try file.set(setting: "folder", of: "repos", to: "~/Developer")
        try file.set(setting: "editor", of: "repos", to: "/Applications/Zed.app")
        try file.set(setting: "folder", of: "notes", to: "~/Notes")
        try file.set(setting: "folder", of: "repos", to: "~/Code")
        try file.set(setting: "editor", of: "repos", to: nil)

        let config = file.read()
        XCTAssertEqual(config.setting("folder", of: "repos"), "~/Code")
        XCTAssertNil(config.setting("editor", of: "repos"))
        XCTAssertEqual(config.setting("folder", of: "notes"), "~/Notes")
        XCTAssertEqual(config.faults, [])
    }

    func testASettingKeepsQuotesBackslashesAndNewLines() throws {
        let value = "a \"b\" \\c\nd"

        try file.set(setting: "note", of: "x", to: value)

        XCTAssertEqual(file.read().setting("note", of: "x"), value)
    }

    func testATableItCannotReadSurvivesASave() throws {
        let cases: [(text: String, faults: [String]?)] = [
            ("[[keys]]\nspot = \"a\"\nkey = \"hyper+k\"\nwhen = \"held\"\n", nil),
            ("[[themes]]\nname = \"dark\"\ntones = [\"a\", \"b\"]\n", ["config.toml: themes is not a setting."]),
            ("[look]\nink = \"#FFFFFF\"\n", ["config.toml: look is not a setting."])
        ]

        for table in cases {
            try write(table.text)

            try file.pin("x", on: true)

            let text = try String(contentsOf: file.url, encoding: .utf8)
            XCTAssertTrue(text.contains(table.text), text)
            XCTAssertEqual(file.read().arrangement.pinned, ["x"], table.text)
            if let faults = table.faults { XCTAssertEqual(file.read().faults, faults, table.text) }
        }
    }

    func testAStoreItCannotReadSurvivesASave() throws {
        let store = "[[stores]]\nrelay = \"relay.example.com\"\nnote = \"mine\"\n"
        try write(store)

        try file.pin("x", on: true)

        let text = try String(contentsOf: file.url, encoding: .utf8)
        XCTAssertTrue(text.contains(store), text)
    }

    func testAFieldOfASpotThatItCannotReadSurvivesASaveOfAnotherField() throws {
        let fields = [
            "size = \"huge\"", "size = 4", "panel = \"yes\"", "key = \"hyper+k\"", "colour = \"red\"", "places = \"left\"", "commands = 4",
            "desktop = \"on\"", "desktop = { on = true, size = \"huge\" }", "places = { 4 = \"0 2\", six = \"1 1\" }", "commands = { add = \"jot\", drop = 4 }"
        ]
        for field in fields {
            try write("[[spots]]\nid = \"a\"\n\(field)\n")
            XCTAssertEqual(file.read().faults.count, 1, field)

            try file.change { $0.arrangement.set(isInSearch: false, of: "a") }

            let text = try String(contentsOf: file.url, encoding: .utf8)
            XCTAssertTrue(text.contains("\n\(field)\n"), text)
            XCTAssertEqual(file.read().arrangement.isInSearch(of: "a"), false, field)
        }
    }

    func testAChangeOfAFieldThatItCannotReadReplacesIt() throws {
        let changes: [(field: String, change: (inout SpotChoices) -> Void, line: String?)] = [
            ("size = \"huge\"", { $0.set(size: .wide, of: "a") }, "size = \"wide\""),
            ("panel = \"yes\"", { $0.set(isOnPanel: true, of: "a") }, "panel = true"),
            ("key = \"hyper+k\"", { $0.set(key: ActionKey(text: "cmd+k"), of: "a") }, "key = \"cmd+k\""),
            ("key = \"hyper+k\"", { $0.set(key: nil, of: "a") }, nil),
            ("places = { 4 = \"left\", 6 = \"right\" }", { $0.set(cell: PanelCell(row: 1, column: 2), of: "a", columns: 4) }, "places = { 4 = \"1 2\", 6 = \"right\" }"),
            ("desktop = { on = true, size = \"huge\" }", { $0.changeDesktop(of: "a") { $0.size = .wide } }, "desktop = { on = true, size = \"wide\" }")
        ]
        for (field, change, line) in changes {
            try write("[[spots]]\nid = \"a\"\n\(field)\n")

            try file.change { change(&$0.arrangement) }

            let text = try String(contentsOf: file.url, encoding: .utf8)
            XCTAssertEqual(text, "[[spots]]\nid = \"a\"\n\(line.map { $0 + "\n" } ?? "")")
        }
    }

    func testOtherWritesKeepTheSettings() throws {
        try file.set(setting: "folder", of: "repos", to: "~/Code")

        try file.set("panel-key", to: "option+space")
        try file.pin("cpu", on: true)
        try file.write(keys: [GlobalKey(spot: "move", command: "left", shortcut: try XCTUnwrap(Shortcut(text: "ctrl+left")))])

        XCTAssertEqual(file.read().setting("folder", of: "repos"), "~/Code")
        XCTAssertEqual(file.read().keys.map(\.act), [.command("left")])
    }

    func testWritesAtTheSameTimeLoseNoSetting() throws {
        let file = file

        DispatchQueue.concurrentPerform(iterations: 20) { index in
            try? file.set(setting: "key\(index)", of: "spot", to: "\(index)")
        }

        let config = file.read()
        XCTAssertEqual((0..<20).compactMap { config.setting("key\($0)", of: "spot") }, (0..<20).map(String.init))
    }

    func testASettingWithNoKeyIsAFault() throws {
        try write("[[settings]]\nspot = \"repos\"\nvalue = \"x\"\n")

        XCTAssertEqual(file.read().faults, ["config.toml: a setting needs a spot, a key and a value."])
    }

    func testASpotNameWithAQuoteSurvivesASave() throws {
        try file.pin("a\"b\\c", on: true)
        try file.set(setting: "x", of: "y", to: "z")

        XCTAssertEqual(file.read().arrangement.pinned, ["a\"b\\c"])
        XCTAssertEqual(file.read().faults, [])
    }

    func testAKeyWithAQuoteInItsSpotAndCommandSurvivesASave() throws {
        let key = GlobalKey(spot: "a\"b", command: "c\\d\"", shortcut: try XCTUnwrap(Shortcut(text: "ctrl+left")))

        try file.write(keys: [key])

        XCTAssertEqual(file.read().keys, [key])
        XCTAssertEqual(file.read().faults, [])
    }

    func testAChangeReadsOnceAndWritesOnce() throws {
        let disk = FakeDisk(text: "panel-key = \"cmd+k\"\n\n[[spots]]\nid = \"a\"\n")
        let file = ConfigFile(url: file.url, disk: disk)

        try file.change { config in
            config.arrangement.set(isOnPanel: true, of: "b")
            config.assign(.shake, to: "a", act: .float)
            config.set(setting: "folder", of: "a", to: "~/Code")
            config.set(theme: "Dusk")
        }

        XCTAssertEqual(disk.reads, 1)
        XCTAssertEqual(disk.writes, 1)
        let config = Config(text: disk.text ?? "")
        XCTAssertEqual(config.arrangement.pinned, ["b"])
        XCTAssertEqual(config.keys.map(\.trigger), [.shake])
        XCTAssertEqual(config.setting("folder", of: "a"), "~/Code")
        XCTAssertEqual(config.theme, "Dusk")
        XCTAssertEqual(config.panelKey, Shortcut(text: "cmd+k"))
    }

    func testAChangeThatChangesNothingWritesNothing() throws {
        let disk = FakeDisk(text: "theme = \"Dusk\"\n")
        let file = ConfigFile(url: file.url, disk: disk)

        try file.change { $0.set(theme: "Dusk") }

        XCTAssertEqual(disk.writes, 0)
    }

    func testAChangeFromAKeptConfigReadsNoFileUntilAnotherWriteChangesIt() throws {
        let disk = FakeDisk(text: "[[spots]]\nid = \"a\"\n")
        let file = ConfigFile(url: file.url, disk: disk)
        let kept = file.readKept()
        let reads = disk.reads

        let next = try file.change(from: kept) { $0.arrangement.set(isOnPanel: true, of: "a") }

        XCTAssertEqual(disk.reads, reads)
        XCTAssertEqual(next.config, Config(text: disk.text ?? ""))

        disk.put((disk.text ?? "") + "\n[[settings]]\nspot = \"a\"\nkey = \"k\"\nvalue = \"v\"\n")
        let last = try file.change(from: next) { $0.arrangement.set(isOnPanel: true, of: "b") }

        XCTAssertEqual(disk.reads, reads + 1)
        XCTAssertEqual(last.config.setting("k", of: "a"), "v")
        XCTAssertEqual(last.config.arrangement.pinned, ["a", "b"])
    }

    func testAFileThatCannotBeReadIsNotWrittenFromAKeptConfig() throws {
        let disk = FakeDisk(text: "panel-key\n")
        let file = ConfigFile(url: file.url, disk: disk)

        XCTAssertThrowsError(try file.change(from: file.readKept()) { $0.set(theme: "Dusk") })
        XCTAssertEqual(disk.text, "panel-key\n")
    }

    func testACarefulLineOfAnOlderConfigIsReadAndIgnored() {
        XCTAssertEqual(Config(text: "careful = true\n").faults, [])
        XCTAssertEqual(Config(text: "careful = 3\n").faults, [])
        XCTAssertEqual(Config(text: "careful = true\n").text, "careful = true\n")
    }

    func testTheSectionsThatDifferNameEachFieldAndTheRest() {
        let config = Config(text: "")

        XCTAssertEqual(Config(text: "panel-key = \"cmd+k\"\n").sections(differingFrom: config), [.keys])
        XCTAssertEqual(Config(text: "[[keys]]\nspot = \"a\"\nkey = \"shake\"\n").sections(differingFrom: config), [.keys])
        XCTAssertEqual(Config(text: "[[spots]]\nid = \"a\"\n").sections(differingFrom: config), [.spots])
        XCTAssertEqual(Config(text: "[[settings]]\nspot = \"a\"\nkey = \"k\"\nvalue = \"v\"\n").sections(differingFrom: config), [.settings])
        XCTAssertEqual(Config(text: "careful = true\n").sections(differingFrom: config), [])
        XCTAssertEqual(Config(text: "columns = 6\n").sections(differingFrom: config), [.columns])
        XCTAssertEqual(Config(text: "look = \"dark\"\n").sections(differingFrom: config), [.rest])
        XCTAssertEqual(Config(text: "theme = \"Dusk\"\n").sections(differingFrom: config), [])
        XCTAssertEqual(Config(text: "[[keys]]\nspot = \"a\"\n").sections(differingFrom: config), [.rest])
        XCTAssertEqual(Config(text: "[[themes]]\nname = \"dark\"\n").sections(differingFrom: Config(text: "[[themes]]\nname = \"light\"\n")), [.rest])
        XCTAssertEqual(config.sections(differingFrom: config), [])
    }

    func testTheStampOfTheFileHoldsUntilAWriteAndAKeptConfigSeesTheWriteOfAnother() throws {
        try file.pin("a", on: true)
        let kept = file.readKept()

        XCTAssertEqual(LocalDisk().readStamp(of: file.url), LocalDisk().readStamp(of: file.url))
        XCTAssertEqual(try file.change(from: kept) { _ in }, kept)

        try file.set(setting: "k", of: "a", to: "v")
        let next = try file.change(from: kept) { $0.arrangement.set(isOnPanel: true, of: "b") }

        XCTAssertNotEqual(next, kept)
        XCTAssertEqual(file.read().setting("k", of: "a"), "v")
        XCTAssertEqual(file.read().arrangement.pinned, ["a", "b"])
        XCTAssertEqual(next.config, file.read())
    }

    func testAValueWithACombiningMarkAfterAQuoteABackslashOrANewLineSurvivesASave() throws {
        let values = ["\u{301}x", "a\\\u{301}", "a\n\u{301}b", "\"\u{FE0F}", "\u{200D}\u{1F467}", "a\t\u{308}"]

        for (index, value) in values.enumerated() {
            try file.set(setting: "k\(index)", of: value, to: value)
            try file.pin(value, on: true)
        }

        let config = file.read()
        XCTAssertEqual(config.faults, [])
        XCTAssertEqual(config.settings.map(\.value).map { Array($0.unicodeScalars) }, values.map { Array($0.unicodeScalars) })
        XCTAssertEqual(config.settings.map(\.spot).map { Array($0.unicodeScalars) }, values.map { Array($0.unicodeScalars) })
        XCTAssertEqual(config.arrangement.pinned.count, values.count)
    }

    func testAFileThatIsNotTextIsAFaultAndIsNotWritten() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let bytes = Data([0xFF, 0xFE, 0x00, 0x41])
        try bytes.write(to: file.url)

        XCTAssertFalse(file.read().isReadable)
        XCTAssertEqual(file.read().faults.count, 1)
        XCTAssertNil(file.read().panelKey)
        XCTAssertThrowsError(try file.pin("a", on: true))
        XCTAssertThrowsError(try file.change(from: file.readKept()) { $0.set(theme: "Dusk") })
        XCTAssertThrowsError(try file.begin(naming: ["a"]))
        XCTAssertEqual(try Data(contentsOf: file.url), bytes)
    }

    func testClipboardHistoryMergesIntoClipboardWithItsSwitchSettingsAndKey() {
        let config = Config(text: """
        [[settings]]
        spot = "clipboard"
        key = "enabled"
        value = "true"

        [[settings]]
        spot = "clipboard"
        key = "attachment"
        value = "false"

        [[settings]]
        spot = "clipboard-history"
        key = "enabled"
        value = "false"

        [[settings]]
        spot = "clipboard-history"
        key = "keep"
        value = "7 days"

        [[keys]]
        spot = "clipboard-history"
        key = "ctrl+option+v"

        [[spots]]
        id = "clipboard-history"
        """)

        XCTAssertEqual(config.faults, [])
        XCTAssertEqual(config.settings.map { "\($0.spot) \($0.key) \($0.value)" }, ["clipboard enabled false", "clipboard keep 7 days"])
        XCTAssertEqual(config.arrangement.isOn(.attachment, of: "clipboard", over: SpotChoices()), false)
        XCTAssertEqual(config.keys.map(\.spot), ["clipboard"])
        XCTAssertFalse(config.arrangement.choices.contains { $0.id == "clipboard-history" })
        XCTAssertFalse(config.text.contains("clipboard-history"))
    }

    func testClipboardStaysOffWhenClipboardHistoryWasNeverOn() {
        let config = Config(text: "[[settings]]\nspot = \"clipboard\"\nkey = \"enabled\"\nvalue = \"true\"\n\n[[settings]]\nspot = \"clipboard-history\"\nkey = \"keep\"\nvalue = \"7 days\"\n")

        XCTAssertNil(config.setting("enabled", of: "clipboard"))
    }

    func testAWriteThroughALinkChangesTheFileItNamesAndKeepsTheLink() throws {
        let kept = folder.deletingLastPathComponent().appendingPathComponent("dotfiles/openspot.toml")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: kept.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: file.url, withDestinationURL: kept)

        for name in ["notes", "clock"] {
            try file.pin(name, on: true)

            XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: file.url.path), kept.path)
            XCTAssertTrue(try String(contentsOf: kept, encoding: .utf8).contains("id = \"\(name)\""), name)
        }
    }

    func testAKeptConfigSeesAChangeOfTheFileThatItsLinkNames() throws {
        let kept = folder.deletingLastPathComponent().appendingPathComponent("openspot.toml")
        try "columns = 6\n".write(to: kept, atomically: true, encoding: .utf8)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: file.url, withDestinationURL: kept)
        let read = file.readKept()

        try "columns = 8 # wide\n".write(to: kept, atomically: true, encoding: .utf8)

        XCTAssertEqual(file.readKept(unlessCurrent: read).config.panel.columns, 8)
    }
}
