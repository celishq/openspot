import XCTest
@testable import OpenspotCore

final class ReservedSettingTests: XCTestCase {
    private func call(_ words: String...) -> CommandLineCall? {
        CommandLineCall(arguments: words, environment: [:])
    }

    func testASettingOfAPlaceOfASpotRunsTheCallThatDoesTheWork() {
        XCTAssertEqual(call("setting", "set", "--spot", "notes", "menubar", "true")?.value as? SettingCommand, .place(spot: "notes", place: .menuBar, isOn: true))
        XCTAssertEqual(call("setting", "set", "--spot", "notes", "window", "true")?.value as? SettingCommand, .place(spot: "notes", place: .window, isOn: true))
        XCTAssertEqual(call("setting", "set", "--spot", "selection", "attachment", "false")?.value as? SettingCommand, .set(spot: "selection", key: "attachment", value: "false"))
        XCTAssertEqual(call("setting", "set", "--spot", "selection", "attachment", "true")?.value as? SettingCommand, .set(spot: "selection", key: "attachment", value: nil))
        XCTAssertEqual(
            call("setting", "set", "--spot", "selection", "attachment", "no")?.value as? CallFault,
            .refused("`attachment` takes `true` or `false`, such as `openspot setting set --spot selection attachment false`.")
        )
        XCTAssertEqual(call("setting", "set", "--spot", "notes", "enabled", "false")?.value as? SettingCommand, .set(spot: "notes", key: "enabled", value: "false"))
        XCTAssertEqual(call("setting", "set", "--spot", "shelf", "float", "shake")?.value as? SettingCommand, .key(spot: "shelf", act: .float, key: "shake"))
        XCTAssertEqual(call("setting", "set", "--spot", "move", "key.left", "ctrl+left")?.value as? SettingCommand, .key(spot: "move", act: .command("left"), key: "ctrl+left"))
        XCTAssertEqual(call("setting", "set", "--spot", "move", "key.left")?.value as? SettingCommand, .key(spot: "move", act: .command("left"), key: nil))
        XCTAssertEqual(call("setting", "set", "--spot", "notes", "open", "ctrl+option+n")?.value as? SettingCommand, .key(spot: "notes", act: .open, key: "ctrl+option+n"))
        XCTAssertEqual(call("setting", "set", "--spot", "notes", "open")?.value as? SettingCommand, .key(spot: "notes", act: .open, key: nil))
    }

    func testASettingOfTheAppRunsTheCallThatDoesTheWork() {
        XCTAssertEqual(call("setting", "set", "--spot", "openspot", "login", "true")?.value as? SettingCommand, .login(true))
        XCTAssertEqual(call("setting", "set", "--spot", "openspot", "link", "false")?.value as? SettingCommand, .link(false))
        XCTAssertEqual(call("setting", "set", "--spot", "openspot", "slow", "true")?.value as? SettingCommand, .slow(true))
        XCTAssertEqual(call("setting", "set", "--spot", "openspot", "theme", "Night")?.value as? SettingCommand, .theme("Night"))
        XCTAssertEqual(call("setting", "set", "--spot", "openspot", "panel-key", "ctrl+space")?.value as? SettingCommand, .appKey(name: "panel-key", key: "ctrl+space"))
        XCTAssertEqual(call("setting", "set", "--spot", "openspot", "fix-key", "ctrl+f")?.value as? SettingCommand, .appKey(name: "fix-key", key: "ctrl+f"))
        XCTAssertEqual(call("setting", "set", "--spot", "openspot", "login", "yes")?.value as? CallFault, .refused("`login` takes `true` or `false`, such as `openspot setting set --spot openspot login true`."))
    }

    func testAnOwnValueOfASpotStaysAValue() {
        XCTAssertEqual(call("setting", "set", "--spot", "repos", "folder", "/tmp")?.value as? SettingCommand, .set(spot: "repos", key: "folder", value: "/tmp"))
    }

    func testTheUseOfASettingIsTheUseOfTheCallThatItRuns() {
        XCTAssertEqual(SpotUseCall(arguments: ["setting", "set", "--spot", "openspot", "login", "true"], of: "a")?.use, .app)
        XCTAssertEqual(SpotUseCall(arguments: ["setting", "set", "--spot", "notes", "menubar", "true"], of: "a")?.use, .app)
        XCTAssertNil(SpotUseCall(arguments: ["setting", "set", "folder", "/tmp"], of: "a"))
    }

    func testASettingCannotTakeAKeyThatOpenspotKeepsForThePerson() throws {
        let folder = try temporaryFolder()
        for (key, type) in [("menubar", "text"), ("search", "bool")] {
            let url = folder.appendingPathComponent("\(key).sh")
            try "#!/bin/sh\n".writeScript(to: url, toml: "title = 'Notes'\n\n[settings]\n\(key) = { type = '\(type)' }")

            XCTAssertThrowsError(try SpotFile(file: url, id: "notes"), key) { error in
                XCTAssertEqual((error as? SpotError)?.reason, "Notes has [settings] \(key), a key that Openspot keeps for the person. Give the setting another name.")
            }
        }
    }
}
