import XCTest
@testable import OpenspotCore

final class ActionKeyTests: XCTestCase {
    func testReadsAKeyWithItsModifiers() {
        XCTAssertEqual(ActionKey(text: "cmd+shift+N"), ActionKey(name: "n", isCommand: true, isShift: true))
        XCTAssertEqual(ActionKey(text: "cmd+return"), ActionKey(name: "return", isCommand: true))
    }

    func testRefusesWhatItCannotRead() {
        XCTAssertNil(ActionKey(text: "ctrl+n"))
        XCTAssertNil(ActionKey(text: "cmd+space"))
        XCTAssertNil(ActionKey(text: ""))
    }

    func testACommandKeyOnANonLatinLayoutGoesByTheLatinLetterOfTheSameKey() {
        let latin = KeyLayout(keys: [14: "e", 45: "n"])
        XCTAssertEqual(ActionKey(typed: "у", code: 14, isCommand: true, isShift: false, latin: latin), ActionKey(name: "e", isCommand: true))
        XCTAssertEqual(ActionKey(typed: "Т", code: 45, isCommand: true, isShift: true, latin: latin), ActionKey(name: "n", isCommand: true, isShift: true))
    }

    func testACommandKeyOnALatinLayoutKeepsItsOwnLetter() {
        let latin = KeyLayout(keys: [12: "q"])
        XCTAssertEqual(ActionKey(typed: "a", code: 12, isCommand: true, isShift: false, latin: latin), ActionKey(name: "a", isCommand: true))
    }

    func testAKeyWithNoCommandTypesItsOwnLetter() {
        let latin = KeyLayout(keys: [17: "t"])
        XCTAssertEqual(ActionKey(typed: "е", code: 17, isCommand: false, isShift: false, latin: latin), ActionKey(name: "е"))
    }

    func testACommandKeyWithNoLatinLayoutKeepsItsOwnLetter() {
        XCTAssertEqual(ActionKey(typed: "у", code: 14, isCommand: true, isShift: false, latin: nil), ActionKey(name: "у", isCommand: true))
    }

    func testWritesTheKeyAsTheMacDoes() {
        XCTAssertEqual(ActionKey(text: "cmd+return")?.label, "⌘⏎")
        XCTAssertEqual(ActionKey(text: "cmd+backspace")?.label, "⌘⌫")
        XCTAssertEqual(ActionKey(text: "cmd+shift+n")?.label, "⇧⌘N")
    }

    func testAKeyOfThePanelAndAGlobalKeyWriteOneKeyAlike() {
        XCTAssertEqual(ActionKey(text: "cmd+shift+n")?.label, Shortcut(text: "cmd+shift+n")?.label)
        XCTAssertEqual(ActionKey(text: "cmd+return")?.label, Shortcut(text: "cmd+return")?.label)
        XCTAssertEqual(ActionKey(text: "cmd+shift+n")?.text, Shortcut(text: "shift+cmd+n")?.text)
        XCTAssertEqual(ActionKey(label: "⇧⌘N"), ActionKey(text: "cmd+shift+n"))
    }

    func testReadsTheLabelThatItWrites() {
        XCTAssertEqual(ActionKey(label: "⇧⌘N"), ActionKey(name: "n", isCommand: true, isShift: true))
        XCTAssertEqual(ActionKey(label: "⌘⏎"), ActionKey(name: "return", isCommand: true))
        XCTAssertEqual(ActionKey(label: "⏎"), ActionKey(name: "return"))
        XCTAssertEqual(ActionKey(label: "↩"), ActionKey(name: "return"))
        XCTAssertEqual(ActionKey(label: "⌘⌫"), ActionKey(name: "backspace", isCommand: true))
        XCTAssertEqual(ActionKey(label: "Esc"), ActionKey(name: "escape"))
        XCTAssertEqual(ActionKey(label: "⌘K"), ActionKey(name: "k", isCommand: true))
        XCTAssertNil(ActionKey(label: "⇧"))
        for text in ["cmd+shift+n", "cmd+return", "escape", "cmd+backspace", "s"] {
            let key = ActionKey(text: text)
            XCTAssertEqual(key.flatMap { ActionKey(label: $0.label) }, key, text)
        }
    }
}
