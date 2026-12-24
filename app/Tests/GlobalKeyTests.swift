import XCTest
@testable import OpenspotCore

final class GlobalKeyTests: XCTestCase {
    private func command(toml: String) throws -> Spot {
        let manifest = try Manifest.test(toml, main: "move.sh")
        let spot = try SpotFile(script: URL(fileURLWithPath: "/spots/move.sh"), manifest: manifest, id: "move")
        return try XCTUnwrap(spot.spots.first)
    }

    func testAHeaderListsEachCommandAsABlockAfterABlankCommentLine() throws {
        let spot = try command(toml: "title = 'Move'\n[actions.full]\ntitle = 'Full screen'\n[actions.meet]\ntitle = 'Join: 09:30'\nicon = 'https://example.com/meet.png'")

        XCTAssertEqual(spot.name, "Move")
        XCTAssertEqual(spot.commands.map(\.id), ["full", "meet"])
        XCTAssertEqual(spot.commands.map(\.title), ["Full screen", "Join: 09:30"])
        XCTAssertEqual(spot.commands.map(\.icon), [nil, "https://example.com/meet.png"])
    }

    func testABadCommandRefusesTheSpotAndNamesTheFault() {
        for (block, fault) in [("[actions.show]\ntitle = 'Show'", "takes the name of a handler"), ("[actions.'full now']\ntitle = 'Full'", "needs an ID with no space")] {
            XCTAssertThrowsError(try command(toml: block), block) { error in
                XCTAssertTrue((error as? SpotError)?.reason.contains(fault) == true, "\(block): \(error)")
            }
        }
    }

    func testASettingIsABlockWithATitleOrItsKey() throws {
        let spot = try command(toml: "title = 'Repos'\n[settings]\nfolder = { type = 'text' }\neditor = { type = 'text', title = 'Default app', icon = 'app.badge' }")

        XCTAssertEqual(spot.settings.map(\.id), ["folder", "editor"])
        XCTAssertEqual(spot.settings.map(\.title), ["Folder", "Default app"])
        XCTAssertEqual(spot.settings.map(\.icon), [nil, "app.badge"])
    }

    func testOnlyACommandThatAScriptListsTakesItsKey() throws {
        let folder = try temporaryFolder()
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("move"), toml: "[actions.full]\ntitle = 'Full screen'")
        let shortcut = try XCTUnwrap(Shortcut(text: "ctrl+up"))
        let listed = GlobalKey(spot: "move", command: "full", shortcut: shortcut)
        let unlisted = GlobalKey(spot: "move", command: "rm", shortcut: shortcut)
        let gone = GlobalKey(spot: "gone", command: "full", shortcut: shortcut)

        XCTAssertEqual(try SpotsFolder(url: folder).scan().offered([listed, unlisted, gone]), [listed])
    }

    func testTheFileHoldsKeysAndNamesABadOne() {
        let config = Config(text: """
        [[keys]]
        spot = "windows"
        command = "left"
        key = "ctrl+option+left"

        [[keys]]
        spot = "windows"
        command = "right"
        key = "k"

        [[keys]]
        spot = "windows"
        """)

        XCTAssertEqual(config.keys.map(\.act), [.command("left")])
        XCTAssertEqual(config.keys.first?.trigger.text, "ctrl+option+left")
        XCTAssertEqual(config.faults, ["config.toml: windows right cannot use k.", "config.toml: a key needs a spot and a key."])
    }

    func testAKeyWithNoCommandFloatsItsSpotAndKeepsNoCommandLine() throws {
        let folder = try temporaryFolder()
        let file = ConfigFile(url: folder.appendingPathComponent("config.toml"))
        let config = Config(text: "[[keys]]\nspot = \"shelf\"\nkey = \"ctrl+option+s\"\n\n[[keys]]\ncommand = \"left\"\nkey = \"ctrl+option+left\"\n")

        XCTAssertEqual(config.keys, [GlobalKey(spot: "shelf", act: .float, trigger: .key(try XCTUnwrap(Shortcut(text: "ctrl+option+s"))))])
        XCTAssertEqual(config.faults, ["config.toml: a key needs a spot and a key."])

        try file.write(keys: config.keys)

        XCTAssertEqual(file.read().keys, config.keys)
        XCTAssertFalse(try String(contentsOf: file.url, encoding: .utf8).contains("command"))
    }

    func testAnOpenKeyIsAKeyThatTheFileKeepsAndThatStaysForASpotThatLoads() throws {
        let folder = try temporaryFolder()
        let file = ConfigFile(url: folder.appendingPathComponent("config.toml"))
        let config = Config(text: "[[keys]]\nspot = \"notes\"\nopen = true\nkey = \"ctrl+option+n\"\n\n[[keys]]\nspot = \"mail\"\nopen = \"yes\"\nkey = \"ctrl+option+m\"\n")
        let notes = GlobalKey(spot: "notes", act: .open, trigger: .key(try XCTUnwrap(Shortcut(text: "ctrl+option+n"))))
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("notes"), toml: "[actions.left]\ntitle = 'Left'")
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("hidden"), toml: "stay = 'yes'")

        XCTAssertEqual(config.keys, [notes])
        XCTAssertEqual(config.faults, ["config.toml: the key of mail takes open = true, or no open line."])
        try file.write(keys: config.keys)
        XCTAssertEqual(file.read().keys, [notes])
        XCTAssertTrue(try String(contentsOf: file.url, encoding: .utf8).contains("open = true"))
        let others = [GlobalKey(spot: "gone", act: .open, trigger: notes.trigger), GlobalKey(spot: "hidden", act: .open, trigger: notes.trigger)]
        XCTAssertEqual(try SpotsFolder(url: folder).scan().offered([notes] + others), [notes])
    }

    func testAShakeIsAKeyThatTheFileKeeps() throws {
        let folder = try temporaryFolder()
        let file = ConfigFile(url: folder.appendingPathComponent("config.toml"))
        let config = Config(text: "[[keys]]\nspot = \"shelf\"\nkey = \"shake\"\n")

        XCTAssertEqual(config.keys, [GlobalKey(spot: "shelf", act: .float, trigger: .shake)])
        XCTAssertEqual(config.faults, [])

        try file.write(keys: config.keys)

        XCTAssertEqual(file.read().keys, config.keys)
        XCTAssertTrue(try String(contentsOf: file.url, encoding: .utf8).contains("key = \"shake\""))
        XCTAssertEqual(Trigger.shake.label, "Shake")
        XCTAssertEqual(Trigger(text: "ctrl+space")?.label, "⌃Space")
    }

    func testAFloatKeyStaysForEachSpotThatOffersAFloat() throws {
        let folder = try temporaryFolder()
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("shelf"), toml: "places = ['card']")
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("notes"), toml: "[actions.left]\ntitle = 'Left'")
        try "#!/bin/sh\necho text=cups\n".writeScript(to: folder.spotFile("cups"), toml: "places = ['card']\n[on]\nevery = 60")
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("sheet"), toml: "places = []")
        let shortcut = try XCTUnwrap(Shortcut(text: "ctrl+up"))
        let shelf = GlobalKey(spot: "shelf", act: .float, trigger: .key(shortcut))
        let cups = GlobalKey(spot: "cups", act: .float, trigger: .key(shortcut))
        let notes = GlobalKey(spot: "notes", act: .float, trigger: .key(shortcut))
        let sheet = GlobalKey(spot: "sheet", act: .float, trigger: .key(shortcut))
        let gone = GlobalKey(spot: "gone", act: .float, trigger: .key(shortcut))

        XCTAssertEqual(try SpotsFolder(url: folder).scan().offered([shelf, cups, notes, sheet, gone]), [shelf, cups, sheet])
    }

    func testAKeyOfAnActionThatNeedsAFileIsNotHeld() throws {
        let folder = try temporaryFolder()
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("shelf"), toml: "[actions.keep]\ntitle = 'Keep'\ninputs.files = { type = '[file]', required = true }\n[actions.clear]\ntitle = 'Clear'")
        let shortcut = try XCTUnwrap(Shortcut(text: "ctrl+up"))
        let keep = GlobalKey(spot: "shelf", command: "keep", shortcut: shortcut)
        let clear = GlobalKey(spot: "shelf", command: "clear", shortcut: shortcut)

        XCTAssertEqual(try SpotsFolder(url: folder).scan().offered([keep, clear]), [clear])
    }

    func testSavingThePanelKeepsTheKeys() throws {
        let folder = try temporaryFolder()
        let file = ConfigFile(url: folder.appendingPathComponent("config.toml"))
        let key = GlobalKey(spot: "windows", command: "left", shortcut: try XCTUnwrap(Shortcut(text: "ctrl+option+left")))
        try file.set("panel-key", to: "option+space")
        try file.write(keys: [key])
        var arrangement = SpotChoices()
        arrangement.set(isOnPanel: false, of: "apps")

        try file.write(arrangement)

        XCTAssertEqual(file.read().keys, [key])
        XCTAssertEqual(file.read().panelKey, Shortcut(text: "option+space"))
        XCTAssertEqual(file.read().arrangement.isOnPanel(of: "apps"), false)
        XCTAssertEqual(file.read().faults, [])
    }

    func testAFileItCannotReadKeepsItsTablesOnAWrite() throws {
        let folder = try temporaryFolder()
        let file = ConfigFile(url: folder.appendingPathComponent("config.toml"))
        let text = "[[spots]]\nid = \n"
        try text.write(to: file.url, atomically: true, encoding: .utf8)

        XCTAssertThrowsError(try file.write(keys: []))
        XCTAssertEqual(try String(contentsOf: file.url, encoding: .utf8), text)
    }
}
