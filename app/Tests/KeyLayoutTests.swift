import XCTest
@testable import OpenspotCore

final class KeyLayoutTests: XCTestCase {
    private let latin = KeyLayout(keys: [0: "a", 1: "s", 3: "f", 15: "r", 34: "i", 43: ","])
    private let cyrillic = KeyLayout(keys: [0: "ф", 1: "ы", 3: "а", 15: "к", 34: "ш", 43: "б"])

    func testATextTypedInAnotherLayoutFindsItsTitle() {
        let cases: [(name: String, text: String, titles: [String], found: [String])] = [
            ("another layout", "ыфафкш", ["Notes", "Safari"], ["Safari"]),
            ("latin text, title of the other layout", "f,", ["Notes", "аб"], ["аб"]),
            ("a capital in another layout", "ЫФА", ["Safari"], ["Safari"])
        ]

        for (name, text, titles, found) in cases {
            let items = titles.map { SpotItem(title: $0, run: $0) }
            XCTAssertEqual(SearchQuery(text: text, layouts: [latin, cyrillic]).matching(items).map(\.title), found, name)
        }
    }

    func testTheFormsHoldTheTextOfEachOtherLayout() {
        let cases: [(name: String, text: String, layouts: [KeyLayout], forms: [String])] = [
            ("each other layout", "ыфа", [latin, cyrillic], ["saf", "yfa"]),
            ("a key the layouts lack gives only its latin spelling", "ы1", [latin, cyrillic], ["y1"]),
            ("one layout gives no forms", "saf", [latin], [])
        ]

        for (name, text, layouts, forms) in cases {
            XCTAssertEqual(SearchQuery(text: text, layouts: layouts).forms, forms, name)
        }
    }

    func testTheCodeOfALetterIsWhereTheLayoutPutsIt() {
        let dvorak = KeyLayout(keys: [9: ".", 47: "v"])

        XCTAssertEqual(dvorak.code(of: "v"), 47)
        XCTAssertNil(latin.code(of: "v"))
    }
}
