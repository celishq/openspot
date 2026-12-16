import XCTest
@testable import OpenspotCore

@MainActor
final class KeyMapTests: XCTestCase {
    private let keyboard = Keyboard.mac

    private func row(_ spot: String, _ value: String?) -> SettingRow {
        SettingRow(spot: spot, name: spot.capitalized, key: "open", title: "Open", value: value, kind: .key, section: nil, icon: "cup")
    }

    private func key(_ id: String) throws -> KeyboardKey {
        try XCTUnwrap(keyboard.key(id), "no key \(id)")
    }

    func testTheKeyboardHasEachKeyThatAShortcutTakes() {
        let drawn = Set(keyboard.keys.map(\.id))
        let recorded = (UInt32(0)...127).compactMap { Shortcut(code: $0, modifiers: .option)?.name }
        XCTAssertEqual(recorded.filter { !drawn.contains($0) }, [])
        XCTAssertTrue(keyboard.keys.filter { recorded.contains($0.id) }.allSatisfy { $0.use == .shortcut($0.id) })
        XCTAssertGreaterThan(recorded.count, 50)
    }

    func testEachRowEndsAtTheRightEdgeAndEachPointOnTheKeyboardIsOnAKey() {
        for line in 0..<5 {
            let row = keyboard.keys.filter { Int($0.frame.minY) == line }
            XCTAssertEqual(row.map(\.frame.maxX).max(), keyboard.size.width)
        }
        XCTAssertEqual(keyboard.keys.reduce(0) { $0 + $1.frame.width * $1.frame.height }, keyboard.size.width * keyboard.size.height)
        XCTAssertEqual(keyboard.key(at: CGPoint(x: 12.5, y: 4.2))?.id, "up")
        XCTAssertEqual(keyboard.key(at: CGPoint(x: 12.5, y: 4.7))?.id, "down")
        XCTAssertNil(keyboard.key(at: CGPoint(x: -1, y: 0)))
    }

    func testASignKeyShowsItsOwnerAndTheLineNamesIt() throws {
        let map = KeyMap([row("windows", "option+;")])
        XCTAssertEqual(map.state(of: try key(";"), in: .option).owner?.spot, "windows")
        let line = map.line(for: try key(";"), in: .option)
        XCTAssertEqual(line.label, "⌥;")
        XCTAssertEqual(line.words, "Windows · Open")
    }

    func testAKeyOfMacOSOfAppsOrWithNoModifierIsClosed() throws {
        let map = KeyMap([], system: [TakenKey(shortcut: Shortcut(text: "ctrl+up")!, use: "opens Mission Control")])
        XCTAssertEqual(map.state(of: try key("up"), in: .control), .closed("opens Mission Control"))
        XCTAssertEqual(map.state(of: try key("up"), in: .option), .free)
        XCTAssertEqual(map.state(of: try key("k"), in: .command), .closed("belongs to apps"))
        XCTAssertEqual(map.state(of: try key("k"), in: [.option, .command]), .free)
        XCTAssertEqual(map.state(of: try key("k"), in: []), .closed("needs ⌃, ⌥ or ⌘"))
        XCTAssertEqual(map.state(of: try key("backspace"), in: .option), .closed("can’t be in a shortcut"))
    }

    func testAClashIsMarkedOnItsKey() throws {
        let rows = SettingRows([row("cups", "option+k"), row("mugs", "option+k"), row("jars", "option+j")])
        guard case .clash = rows.keyMap.state(of: try key("k"), in: .option) else { return XCTFail("K shows no clash") }
        guard case .used = rows.keyMap.state(of: try key("j"), in: .option) else { return XCTFail("J is not used") }
    }

    func testATapShowsOnItsModifierInTheLayerWithNoModifier() throws {
        let map = KeyMap([row("cups", "option"), row("mugs", "option+k"), row("jars", "shake")])
        XCTAssertEqual(map.state(of: try key("option"), in: []).owner?.spot, "cups")
        XCTAssertNil(map.state(of: try key("option"), in: .option).owner)
        XCTAssertEqual(map.uses(.option), 2)
        XCTAssertEqual(map.line(for: try key("option"), in: .option).words, "has 2 shortcuts")
        XCTAssertEqual(map.uses(.shift), 0)
    }

    func testOnlyAFreeKeyGivesAShortcutForAnActionWithNone() throws {
        let map = KeyMap([row("cups", "option+k"), row("mugs", nil)])
        XCTAssertEqual(map.unset.map(\.spot), ["mugs"])
        XCTAssertEqual(map.shortcut(of: try key(";"), in: [.control, .option]), "ctrl+option+;")
        XCTAssertNil(map.shortcut(of: try key("k"), in: .option))
        XCTAssertNil(map.shortcut(of: try key("k"), in: .command))
        XCTAssertNil(map.shortcut(of: try key("shift"), in: .option))
    }

    func testTheLayerIsTheHeldKeysThenThePointedRowThenThePickThenTheFullest() async throws {
        let map = KeyMap([row("cups", "option+k"), row("mugs", "option+j"), row("jars", "ctrl+j")])
        let focus = KeyboardFocus(clock: RunClock(sleep: { _, _ in }))
        XCTAssertEqual(focus.layer(in: map), .option)

        focus.toggle(.command, in: map)
        XCTAssertEqual(focus.layer(in: map), [.option, .command])

        focus.enter(row: "jars/open")
        try await wait("the row to be pointed") { focus.row == "jars/open" }
        XCTAssertEqual(focus.layer(in: map), .control)
        XCTAssertTrue(focus.lights(try key("j"), in: map))
        XCTAssertFalse(focus.lights(try key("k"), in: map))

        focus.hold(.shift)
        XCTAssertEqual(focus.layer(in: map), .shift)
        focus.hold([])
        focus.leave(row: "jars/open")
        try await wait("the row to be left") { focus.row == nil }
        XCTAssertEqual(focus.layer(in: map), [.option, .command])
    }
}
