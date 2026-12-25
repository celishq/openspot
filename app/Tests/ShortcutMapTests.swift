import XCTest
@testable import OpenspotCore

@MainActor
final class ShortcutMapTests: XCTestCase {
    private let keyboard = Keyboard.mac

    private func row(_ spot: String, _ value: String?) -> SettingRow {
        SettingRow(spot: spot, name: spot.capitalized, key: "open", title: "Open", value: value, kind: .key, section: nil, icon: "cup")
    }

    private func map(_ rows: [SettingRow], system: [TakenKey] = []) -> ShortcutMap {
        SettingRows(rows, taken: TakenKeys(rows, system: system)).shortcutMap
    }

    private func key(_ id: String) throws -> KeyboardKey {
        try XCTUnwrap(keyboard.key(id), "no key \(id)")
    }

    func testTheKeyboardHasEachKeyThatAShortcutTakes() {
        let drawn = Set(keyboard.keys.map(\.id))
        let recorded = (UInt32(0)...127).compactMap { Shortcut(code: $0, modifiers: .option)?.name }
        XCTAssertEqual(recorded.filter { !drawn.contains($0) }, [])
        XCTAssertTrue(keyboard.keys.filter { recorded.contains($0.id) }.allSatisfy { $0.kind == .shortcut($0.id) })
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
        let map = self.map([row("windows", "option+;")])
        XCTAssertEqual(map.use(of: try key(";"), in: .option).owner?.spot, "windows")
        let line = map.use(of: try key(";"), in: .option)
        XCTAssertEqual(line.label, "⌥;")
        XCTAssertEqual(line.words, "Windows · Open")
    }

    func testAKeyOfMacOSOfAppsOrWithNoModifierIsClosed() throws {
        let map = self.map([], system: [TakenKey(shortcut: Shortcut(text: "ctrl+up")!, use: "opens Mission Control")])
        XCTAssertEqual(map.use(of: try key("up"), in: .control).look, .closed)
        XCTAssertEqual(map.use(of: try key("up"), in: .control).words, "opens Mission Control")
        XCTAssertEqual(map.use(of: try key("up"), in: .option).look, .free)
        XCTAssertEqual(map.use(of: try key("k"), in: .command).look, .closed)
        XCTAssertEqual(map.use(of: try key("k"), in: .command).words, "belongs to apps")
        XCTAssertEqual(map.use(of: try key("k"), in: [.option, .command]).look, .free)
        XCTAssertEqual(map.use(of: try key("k"), in: [.shift, .command]).look, .free)
        XCTAssertEqual(map.use(of: try key("k"), in: []).look, .closed)
        XCTAssertEqual(map.use(of: try key("k"), in: []).words, "needs ⌃ or ⌥")
        XCTAssertEqual(map.use(of: try key("backspace"), in: .option).look, .closed)
        XCTAssertEqual(map.use(of: try key("backspace"), in: .option).words, "can’t be in a shortcut")
    }

    func testAClashIsMarkedOnItsKey() throws {
        let all = [row("cups", "option+k"), row("mugs", "option+k"), row("jars", "option+j")]
        let rows = SettingRows(all, taken: TakenKeys(all))
        XCTAssertEqual(rows.shortcutMap.use(of: try key("k"), in: .option).look, .clash)
        XCTAssertEqual(rows.shortcutMap.use(of: try key("j"), in: .option).look, .used)
    }

    func testATapShowsOnItsModifierInTheLayerWithNoModifier() throws {
        let map = self.map([row("cups", "option"), row("mugs", "option+k"), row("jars", "shake")])
        XCTAssertEqual(map.use(of: try key("option"), in: []).owner?.spot, "cups")
        XCTAssertNil(map.use(of: try key("option"), in: .option).owner)
        XCTAssertEqual(map.count(of: .option), 2)
        XCTAssertEqual(map.use(of: try key("option"), in: .option).words, "has 2 shortcuts")
        XCTAssertEqual(map.count(of: .shift), 0)
    }

    func testAFreeKeyGivesTheShortcutOfItsLayerForAnActionWithNone() throws {
        let map = self.map([row("cups", "option+k"), row("mugs", nil)])
        XCTAssertEqual(map.unset.map(\.spot), ["mugs"])
        XCTAssertEqual(try key(";").trigger(in: [.control, .option])?.text, "ctrl+option+;")
        XCTAssertEqual(map.use(of: try key(";"), in: [.control, .option]).look, .free)
        XCTAssertNil(try key("k").trigger(in: .shift))
        XCTAssertNil(try key("shift").trigger(in: .option))
    }

    func testTheLayerIsTheHeldKeysThenThePointedRowThenThePickThenTheFullest() async throws {
        let map = self.map([row("cups", "option+k"), row("mugs", "option+j"), row("jars", "ctrl+j")])
        let focus = KeyboardFocus(clock: RunClock(sleep: { _, _ in }))
        XCTAssertEqual(focus.pressed(in: map).layer, .option)

        focus.toggle(try key("cmd"), in: map)
        XCTAssertEqual(focus.pressed(in: map).layer, [.option, .command])

        focus.enter(row: "jars/open")
        try await wait("the row to be pointed") { focus.row == "jars/open" }
        XCTAssertEqual(focus.pressed(in: map).layer, .control)
        XCTAssertTrue(focus.lights(try key("j"), in: map))
        XCTAssertFalse(focus.lights(try key("k"), in: map))

        focus.hold(PressedModifiers(left: .shift))
        XCTAssertEqual(focus.pressed(in: map).layer, .shift)
        focus.hold(PressedModifiers())
        focus.leave(row: "jars/open")
        try await wait("the row to be left") { focus.row == nil }
        XCTAssertEqual(focus.pressed(in: map).layer, [.option, .command])
    }

    func testOnlyThePressedSideOfAModifierLights() throws {
        let map = self.map([row("cups", "option+k")])
        let focus = KeyboardFocus(clock: RunClock(sleep: { _, _ in }))
        func lit() -> [String] { keyboard.keys.filter(focus.pressed(in: map).holds).map(\.id) }
        XCTAssertEqual(lit(), ["option"])

        focus.toggle(try key("right-cmd"), in: map)
        XCTAssertEqual(lit(), ["option", "right-cmd"])
        focus.toggle(try key("cmd"), in: map)
        XCTAssertEqual(lit(), ["option", "cmd"])
        focus.toggle(try key("cmd"), in: map)
        XCTAssertEqual(lit(), ["option"])

        focus.hold(PressedModifiers(right: .shift))
        XCTAssertEqual(lit(), ["right-shift"])
    }

    func testAClickedKeyStaysLitUntilThePointerLeavesIt() throws {
        let focus = KeyboardFocus(clock: RunClock(sleep: { _, _ in }))
        focus.point(at: try key("k"))
        focus.click(try key("k"))
        focus.point(at: try key("k"))
        XCTAssertEqual(focus.clicked, "k")
        focus.point(at: try key("j"))
        XCTAssertNil(focus.clicked)
    }
}
