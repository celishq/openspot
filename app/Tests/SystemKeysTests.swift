import XCTest
@testable import OpenspotCore

final class SystemKeysTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder()
    }

    private func write(_ keys: [String: (enabled: Bool, parameters: [Int])]) throws -> SystemKeys {
        var entries: [String: Any] = [:]
        for (id, key) in keys {
            entries[id] = ["enabled": key.enabled, "value": ["parameters": key.parameters, "type": "standard"]] as [String: Any]
        }
        let data = try PropertyListSerialization.data(fromPropertyList: ["AppleSymbolicHotKeys": entries], format: .binary, options: 0)
        let url = folder.appendingPathComponent("com.apple.symbolichotkeys.plist")
        try data.write(to: url)
        return SystemKeys(url: url)
    }

    func testAnEnabledKeyIsTakenWithWhatItDoes() throws {
        let keys = try write(["64": (true, [32, 49, 1048576])])
        XCTAssertEqual(keys.read().filter { $0.use == "opens Spotlight" }.map(\.trigger), [.key(Shortcut(code: 49, modifiers: .command)!)])
    }

    func testTheInputSourceKeysAndFinderSearchSayWhatTheyDo() throws {
        let keys = try write([
            "60": (true, [32, 49, 262144]),
            "61": (true, [32, 49, 786432]),
            "65": (true, [32, 49, 1572864]),
        ])
        XCTAssertEqual(keys.read().filter { $0.use.contains("input source") || $0.use.contains("Finder") }, [
            TakenKey(shortcut: Shortcut(code: 49, modifiers: .control)!, use: "switches to the previous input source"),
            TakenKey(shortcut: Shortcut(code: 49, modifiers: [.control, .option])!, use: "switches to the next input source"),
            TakenKey(shortcut: Shortcut(code: 49, modifiers: [.option, .command])!, use: "opens a Finder search"),
        ])
    }

    func testADisabledKeyAnUnknownIdAndAnEntryWithNoKeyAreNotTaken() throws {
        let keys = try write([
            "64": (false, [32, 49, 1048576]),
            "999": (true, [32, 49, 1048576]),
            "60": (true, [65535, 65535, 0]),
        ])
        XCTAssertFalse(keys.read().contains { $0.use == "opens Spotlight" || $0.use.contains("input source") })
    }

    func testAKeyThatTheFileDoesNotNameKeepsTheShortcutMacOSGivesIt() {
        let taken = SystemKeys(url: folder.appendingPathComponent("none.plist")).read()
        XCTAssertTrue(taken.contains(TakenKey(shortcut: Shortcut(text: "cmd+space")!, use: "opens Spotlight")))
        XCTAssertTrue(taken.contains(TakenKey(shortcut: Shortcut(text: "ctrl+up")!, use: "opens Mission Control")))
        XCTAssertFalse(taken.contains { $0.use.contains("input source") })
    }
}
