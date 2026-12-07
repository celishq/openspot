import XCTest
@testable import OpenspotCore

final class HintWordsTests: XCTestCase {
    private func groups(_ text: String) -> [String] {
        HintWords(text).groups.map { group in
            [group.key.map { "[\($0)]" }, group.words.isEmpty ? nil : group.words].compactMap { $0 }.joined(separator: " ")
        }
    }

    func testAHintSplitsIntoGroupsOfAKeyAndItsWords() {
        let cases: [(name: String, text: String, groups: [String])] = [
            ("a key stays with its words", "Esc Close", ["[Esc] Close"]),
            ("a key stays with its words", "⌘K Actions", ["[⌘K] Actions"]),
            ("a key stays with its words", "⌘N New spot", ["[⌘N] New spot"]),
            ("each group has its own key", "↩ Open   ⌘K Actions   Esc Close", ["[↩] Open", "[⌘K] Actions", "[Esc] Close"]),
            ("tab is a key", "⇥ 3 Attachments   ⏎ Open", ["[⇥] 3 Attachments", "[⏎] Open"]),
            ("tab is a key", "⇥ Next   ⇧⇥ Back   Esc Leave", ["[⇥] Next", "[⇧⇥] Back", "[Esc] Leave"]),
            ("the title of a spot is a group with no key", "Translate  ↩ Open", ["Translate", "[↩] Open"]),
            ("a single letter is a key only with words after it", "S Size   H Hide", ["[S] Size", "[H] Hide"]),
            ("a single letter is a key only with words after it", "X  Esc Close", ["X", "[Esc] Close"]),
            ("a sentence that ends in a key stays words", "Nothing runs until you press ⌘⏎", ["Nothing runs until you press ⌘⏎"]),
            ("no text has no groups", "", [])
        ]

        for (name, text, expected) in cases {
            XCTAssertEqual(groups(text), expected, "\(name): \(text)")
        }
    }
}
