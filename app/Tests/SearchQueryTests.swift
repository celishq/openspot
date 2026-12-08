import XCTest
@testable import OpenspotCore

final class SearchQueryTests: XCTestCase {
    private func item(_ title: String, subtitle: String? = nil) -> SpotItem {
        SpotItem(title: title, subtitle: subtitle, run: title)
    }

    func testWordsWhoseLettersNoRowHoldsFindNothing() {
        let rows = (0..<6000).map { SpotItem(title: "Setting \($0)", subtitle: "System Settings › Pane \($0 % 50)", run: "\($0)", keywords: ["volume", "display", "sound", "power", "network"]) }
        let list = ItemList(items: rows)

        for text in ["zebra", "quiz", "jazz", "fizz", "buzz", "kiwi", "fjord", "zx", "jinx", "quay"] {
            XCTAssertEqual(SearchQuery(text: text, layouts: []).matching(in: [list]).count, 0, text)
        }
    }

    private func titles(_ text: String, in titles: [String], recent: [String] = []) -> [String] {
        SearchQuery(text: text).matching(titles.map { item($0) }, recent: recent).map(\.title)
    }

    func testTheTitlesRankByHowTheTextMatchesThem() {
        let cases: [(name: String, text: String, titles: [String], recent: [String], found: [String])] = [
            ("empty text keeps every item in order", "", ["Safari", "Notes"], [], ["Safari", "Notes"]),
            ("case is ignored", "SAF", ["Safari", "Notes"], [], ["Safari"]),
            ("accents are ignored", "cafe", ["Café", "Notes"], [], ["Café"]),
            ("no match gives no items", "zzz", ["Safari"], [], []),
            ("a word start beats any match", "note", ["Keynote", "Pages Notes"], [], ["Pages Notes", "Keynote"]),
            ("the title start beats a word start", "not", ["Sticky Notes", "Notes"], [], ["Notes", "Sticky Notes"]),
            ("a match may cross words", "studio co", ["Visual Studio Code", "Xcode"], [], ["Visual Studio Code"]),
            ("words typed without spaces find the title", "appstore", ["Notes", "App Store"], [], ["App Store"]),
            ("a word start beats words typed without spaces", "fontbook", ["Font Book", "Pro Fontbook"], [], ["Pro Fontbook", "Font Book"]),
            ("initials match each word", "vsc", ["Xcode", "Visual Studio Code"], [], ["Visual Studio Code"]),
            ("initials may skip a word", "ae", ["Xcode", "Adobe After Effects"], [], ["Adobe After Effects"]),
            ("a capital inside a word starts a word", "ft", ["Loft", "FaceTime"], [], ["FaceTime", "Loft"]),
            ("the whole title beats a title start", "note", ["Notes", "Note"], [], ["Note", "Notes"]),
            ("words match in any order", "code vis", ["Xcode", "Visual Studio Code"], [], ["Visual Studio Code"]),
            ("a word may match initials", "vs code", ["Xcode", "Visual Studio Code"], [], ["Visual Studio Code"]),
            ("letters in order stay in one word", "note", ["Android File Transfer", "Notes"], [], ["Notes"]),
            ("letters in order need three letters", "sf", ["Safari"], [], []),
            ("a recent pick comes first within its match", "s", ["Safari", "Slack", "Mess"], ["Slack"], ["Slack", "Safari", "Mess"]),
            ("a frequent pick beats a later one", "s", ["Signal", "Slack", "Safari"], ["Slack", "Safari", "Safari"], ["Safari", "Slack", "Signal"]),
            ("a recent pick does not beat a better match", "note", ["Keynote", "Notes"], ["Keynote"], ["Notes", "Keynote"]),
            ("recent picks lead an empty search", "", ["Safari", "Notes", "Mail"], ["Mail", "Notes"], ["Mail", "Notes", "Safari"]),
            ("a late pick outweighs many old ones", "s", ["Safari", "Slack"], ["Slack"] + Array(repeating: "Mess", count: 29) + Array(repeating: "Safari", count: 5), ["Slack", "Safari"]),
            ("a Cyrillic spelling finds a Latin title", "сафари", ["Notes", "Safari"], [], ["Safari"]),
            ("a typed match beats a converted match of the same rank", "сафари", ["Safari", "Сафари"], [], ["Сафари", "Safari"]),
            ("a converted query gets no letters-in-order match", "сфр", ["Safari"], [], [])
        ]

        for test in cases {
            XCTAssertEqual(titles(test.text, in: test.titles, recent: test.recent), test.found, test.name)
        }
    }

    func testTheSubtitleAndTheKeywordsRankBelowTheTitle() {
        let cases: [(name: String, text: String, items: [SpotItem], found: [String])] = [
            ("a subtitle match comes last", "note", [item("Mail", subtitle: "Notes app"), item("Keynote")], ["Keynote", "Mail"]),
            ("a word in the title beats a word in the subtitle", "work", [item("Mail", subtitle: "Work inbox"), item("Work Log")], ["Work Log", "Mail"]),
            ("letters in order match last", "sfr", [item("Safari"), item("Mail", subtitle: "sfr box")], ["Mail", "Safari"]),
            ("a keyword finds its item", "smil", [SpotItem(title: "grinning face", run: "a", keywords: ["happy", "smile"]), item("Notes")], ["grinning face"]),
            ("a word in the title beats a keyword", "smile", [SpotItem(title: "grinning face", run: "a", keywords: ["smile"]), item("smile cat")], ["smile cat", "grinning face"]),
            ("a keyword beats a subtitle", "heart", [item("Mail", subtitle: "heart box"), SpotItem(title: "red", run: "b", keywords: ["heart"])], ["red", "Mail"])
        ]

        for test in cases {
            XCTAssertEqual(SearchQuery(text: test.text).matching(test.items).map(\.title), test.found, test.name)
        }
    }

    func testOneWordMayMatchTheTitleAndAnotherTheSubtitle() {
        let items = [item("Chrome", subtitle: "Home profile"), item("Chrome", subtitle: "Work profile")]

        XCTAssertEqual(SearchQuery(text: "chrome work").matching(items).map(\.subtitle), ["Work profile"])
    }

    func testOnlyAOneLetterWordOfLettersNarrowsToTwoLetters() {
        let cases: [(from: String, to: String, narrows: Bool)] = [("s", "sm", true), ("sm", "smi", false), ("s", "smi", false), ("°", "°c", false)]

        for test in cases {
            XCTAssertEqual(SearchQuery(text: test.from, layouts: []).narrows(to: SearchQuery(text: test.to, layouts: [])), test.narrows, "\(test.from) to \(test.to)")
        }
    }

    private func list(_ titles: [String], recent: [String] = []) -> ItemList {
        ItemList(items: titles.map { item($0) }, recent: recent)
    }

    private func found(_ text: String, in lists: [ItemList]) -> [String] {
        SearchQuery(text: text).matching(in: lists).map(\.item.title)
    }

    func testAnEarlierListLeadsUnlessALaterOneMatchesTheTitleBetter() {
        let cases: [(name: String, text: String, lists: [ItemList], found: [String])] = [
            ("the first list wins a match of the same rank", "d", [list(["Docs"]), list(["Dictionary"])], ["Docs", "Dictionary"]),
            ("a later list's title that starts with the text leads one that holds it inside", "note", [list(["Keynote"]), list(["Notes"])], ["Notes", "Keynote"]),
            ("an earlier list wins a title start over a closer title start of a later list", "note", [list(["Notebook"]), list(["Note"])], ["Notebook", "Note"]),
            ("a pick does not lift a row above an earlier list", "s", [list(["Site"]), list(["Safari"], recent: ["Safari"])], ["Site", "Safari"]),
            ("recent picks keep their order within a list", "s", [list(["Safari", "Slack"], recent: ["Slack", "Safari"])], ["Slack", "Safari"]),
            ("an empty search of several lists keeps list order", "", [list(["Docs"]), list(["Apps"])], ["Docs", "Apps"])
        ]

        for test in cases {
            XCTAssertEqual(found(test.text, in: test.lists), test.found, test.name)
        }
    }

    func testAListAfterTheFirstWithNoPickGivesAtMostItsLimit() {
        let lists = [list(["Spot", "Star", "Stop"]), list(["Sa", "Sb", "Sc"]), list(["Sd", "Se", "Sf"], recent: ["Sf"])]

        XCTAssertEqual(SearchQuery(text: "s").matching(in: lists, unpickedLimit: 2).map(\.item.title), ["Spot", "Star", "Stop", "Sa", "Sb", "Sf", "Sd", "Se"])
    }

    func testALimitKeepsTheBestMatchesOfAllLists() {
        let lists = [list(["Spot", "Star", "Stop", "Sun"]), list(["Sa", "Sb", "Sc"], recent: ["Sc", "Sb"]), list(["Sd", "Se", "Sf"], recent: ["Sf"])]
        let all = SearchQuery(text: "s").matching(in: lists, unpickedLimit: 2).map(\.item.title)

        for limit in [1, 3, 5] {
            XCTAssertEqual(SearchQuery(text: "s").matching(in: lists, unpickedLimit: 2, limit: limit).map(\.item.title), Array(all.prefix(limit)))
        }
    }

    func testAMatchTellsWhichListItCameFrom() {
        let matches = SearchQuery(text: "d").matching(in: [list(["Mail"]), list(["Docs"])])

        XCTAssertEqual(matches.map(\.list), [1])
    }

    func testATitleMatchOfALaterListBeatsADetailsMatchOfAnEarlierOne() {
        let lists = [ItemList(items: [item("GitHub", subtitle: "openspot.ai")]), list(["Openspot"])]

        XCTAssertEqual(SearchQuery(text: "openspot").matching(in: lists).map(\.item.title), ["Openspot", "GitHub"])
    }

    func testTypingOnKeepsTheOrderOfTheRowsOnScreen() {
        var search = PanelSearch()
        let lists = [list(["Openspot: github"]), list(["Open Openspot", "Open a fix", "Open"])]
        let shown = { (text: String) in search.matching(SearchQuery(text: text), in: lists, unpickedLimit: 2).map(\.item.title) }

        XCTAssertEqual(shown("ope"), ["Openspot: github", "Open Openspot", "Open a fix"])
        XCTAssertEqual(shown("open"), ["Openspot: github", "Open Openspot", "Open a fix"])
    }

    func testDeletingALetterRanksTheRowsAfresh() {
        var search = PanelSearch()
        let lists = [list(["Open Openspot", "Open"])]

        XCTAssertEqual(search.matching(SearchQuery(text: "open"), in: lists).map(\.item.title), ["Open", "Open Openspot"])
        XCTAssertEqual(search.matching(SearchQuery(text: "ope"), in: lists).map(\.item.title), ["Open Openspot", "Open"])
    }

    func testTheGlyphFindsItsItemFirst() {
        let items = [item("arrow"), SpotItem(title: "rightwards arrow", run: "→", picture: .glyph("→")), SpotItem(title: "red heart", run: "❤️", picture: .glyph("❤️"))]

        XCTAssertEqual(SearchQuery(text: "→").matching(items).map(\.title), ["rightwards arrow"])
        XCTAssertEqual(SearchQuery(text: "❤").matching(items).map(\.title), ["red heart"])
    }

    func testTheFormsAreTheConvertedTexts() {
        XCTAssertEqual(SearchQuery(text: "сафари").forms, ["safari"])
        XCTAssertEqual(SearchQuery(text: "safari").forms, [])
    }

    func testAListFindsAnItemByWhatItIsAboutAfterEachNameMatch() {
        let list = SearchList(["Caffeinate", "Awake Clock", "Calculator"]) { name in
            SearchText(title: name, about: name == "Caffeinate" ? ["Keeps the Mac awake while it works."] : [])
        }

        XCTAssertEqual(list.matching(SearchQuery(text: "keep my mac awake")), ["Caffeinate"])
        XCTAssertEqual(list.matching(SearchQuery(text: "awake")), ["Awake Clock", "Caffeinate"])
    }
}
