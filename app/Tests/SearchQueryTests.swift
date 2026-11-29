import XCTest
@testable import OpenspotCore

final class SearchQueryTests: XCTestCase {
    private func item(_ title: String, subtitle: String? = nil) -> SpotItem {
        SpotItem(title: title, subtitle: subtitle, run: title)
    }

    func testASearchSkipsQuicklyTheRowsThatLackItsLetters() {
        let rows = (0..<6000).map { SpotItem(title: "Setting \($0)", subtitle: "System Settings › Pane \($0 % 50)", run: "\($0)", keywords: ["volume", "display", "sound", "power", "network"]) }
        let list = ItemList(items: rows)
        let started = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)

        for text in ["zebra", "quiz", "jazz", "fizz", "buzz", "kiwi", "fjord", "zx", "jinx", "quay"] {
            XCTAssertEqual(SearchQuery(text: text, layouts: []).matching(in: [list]).count, 0)
        }

        XCTAssertLessThan(Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - started) / 1_000_000_000, 0.5)
    }

    private func titles(_ text: String, in titles: [String], recent: [String] = []) -> [String] {
        SearchQuery(text: text).matching(titles.map { item($0) }, recent: recent).map(\.title)
    }

    func testEmptyTextKeepsEveryItemInOrder() {
        XCTAssertEqual(titles("", in: ["Safari", "Notes"]), ["Safari", "Notes"])
    }

    func testMatchesIgnoringCaseAndAccents() {
        XCTAssertEqual(titles("SAF", in: ["Safari", "Notes"]), ["Safari"])
        XCTAssertEqual(titles("cafe", in: ["Café", "Notes"]), ["Café"])
    }

    func testNoMatchGivesNoItems() {
        XCTAssertEqual(titles("zzz", in: ["Safari"]), [])
    }

    func testAWordStartBeatsAnyMatch() {
        XCTAssertEqual(titles("note", in: ["Keynote", "Pages Notes"]), ["Pages Notes", "Keynote"])
    }

    func testTheTitleStartBeatsAWordStart() {
        XCTAssertEqual(titles("not", in: ["Sticky Notes", "Notes"]), ["Notes", "Sticky Notes"])
    }

    func testAMatchMayCrossWords() {
        XCTAssertEqual(titles("studio co", in: ["Visual Studio Code", "Xcode"]), ["Visual Studio Code"])
    }

    func testWordsTypedWithoutSpacesFindTheTitle() {
        XCTAssertEqual(titles("appstore", in: ["Notes", "App Store"]), ["App Store"])
    }

    func testAWordStartBeatsWordsTypedWithoutSpaces() {
        XCTAssertEqual(titles("fontbook", in: ["Font Book", "Pro Fontbook"]), ["Pro Fontbook", "Font Book"])
    }

    func testInitialsMatchEachWord() {
        XCTAssertEqual(titles("vsc", in: ["Xcode", "Visual Studio Code"]), ["Visual Studio Code"])
    }

    func testInitialsMaySkipAWord() {
        XCTAssertEqual(titles("ae", in: ["Xcode", "Adobe After Effects"]), ["Adobe After Effects"])
    }

    func testACapitalInsideAWordStartsAWord() {
        XCTAssertEqual(titles("ft", in: ["Loft", "FaceTime"]), ["FaceTime", "Loft"])
    }

    func testASubtitleMatchComesLast() {
        let items = [item("Mail", subtitle: "Notes app"), item("Keynote")]

        XCTAssertEqual(SearchQuery(text: "note").matching(items).map(\.title), ["Keynote", "Mail"])
    }

    func testTheWholeTitleBeatsATitleStart() {
        XCTAssertEqual(titles("note", in: ["Notes", "Note"]), ["Note", "Notes"])
    }

    func testWordsMatchInAnyOrder() {
        XCTAssertEqual(titles("code vis", in: ["Xcode", "Visual Studio Code"]), ["Visual Studio Code"])
    }

    func testAWordMayMatchInitials() {
        XCTAssertEqual(titles("vs code", in: ["Xcode", "Visual Studio Code"]), ["Visual Studio Code"])
    }

    func testOneWordMayMatchTheTitleAndAnotherTheSubtitle() {
        let items = [item("Chrome", subtitle: "Home profile"), item("Chrome", subtitle: "Work profile")]

        XCTAssertEqual(SearchQuery(text: "chrome work").matching(items).map(\.subtitle), ["Work profile"])
    }

    func testAWordInTheTitleBeatsAWordInTheSubtitle() {
        let items = [item("Mail", subtitle: "Work inbox"), item("Work Log")]

        XCTAssertEqual(SearchQuery(text: "work").matching(items).map(\.title), ["Work Log", "Mail"])
    }

    func testLettersInOrderMatchLast() {
        let items = [item("Safari"), item("Mail", subtitle: "sfr box")]

        XCTAssertEqual(SearchQuery(text: "sfr").matching(items).map(\.title), ["Mail", "Safari"])
    }

    func testLettersInOrderStayInOneWord() {
        XCTAssertEqual(titles("note", in: ["Android File Transfer", "Notes"]), ["Notes"])
    }

    func testAOneLetterWordNarrowsToTwoLetters() {
        XCTAssertTrue(SearchQuery(text: "s", layouts: []).narrows(to: SearchQuery(text: "sm", layouts: [])))
    }

    func testAWordThatReachesThreeLettersDoesNotNarrow() {
        XCTAssertFalse(SearchQuery(text: "sm", layouts: []).narrows(to: SearchQuery(text: "smi", layouts: [])))
        XCTAssertFalse(SearchQuery(text: "s", layouts: []).narrows(to: SearchQuery(text: "smi", layouts: [])))
    }

    func testAShortTextOfOtherCharactersDoesNotNarrow() {
        XCTAssertFalse(SearchQuery(text: "°", layouts: []).narrows(to: SearchQuery(text: "°c", layouts: [])))
    }

    func testLettersInOrderNeedThreeLetters() {
        XCTAssertEqual(titles("sf", in: ["Safari"]), [])
    }

    func testARecentPickComesFirstWithinItsMatch() {
        XCTAssertEqual(titles("s", in: ["Safari", "Slack", "Mess"], recent: ["Slack"]), ["Slack", "Safari", "Mess"])
    }

    func testAFrequentPickBeatsALaterOne() {
        XCTAssertEqual(titles("s", in: ["Signal", "Slack", "Safari"], recent: ["Slack", "Safari", "Safari"]), ["Safari", "Slack", "Signal"])
    }

    func testARecentPickDoesNotBeatABetterMatch() {
        XCTAssertEqual(titles("note", in: ["Keynote", "Notes"], recent: ["Keynote"]), ["Notes", "Keynote"])
    }

    func testRecentPicksLeadAnEmptySearch() {
        XCTAssertEqual(titles("", in: ["Safari", "Notes", "Mail"], recent: ["Mail", "Notes"]), ["Mail", "Notes", "Safari"])
    }

    private func list(_ titles: [String], recent: [String] = []) -> ItemList {
        ItemList(items: titles.map { item($0) }, recent: recent)
    }

    private func found(_ text: String, in lists: [ItemList]) -> [String] {
        SearchQuery(text: text).matching(in: lists).map(\.item.title)
    }

    func testTheFirstListWinsAMatchOfTheSameRank() {
        XCTAssertEqual(found("d", in: [list(["Docs"]), list(["Dictionary"])]), ["Docs", "Dictionary"])
    }

    func testABetterMatchBeatsAnEarlierList() {
        XCTAssertEqual(found("note", in: [list(["Keynote"]), list(["Notes"])]), ["Notes", "Keynote"])
    }

    func testARecentPickBeatsAnEarlierList() {
        XCTAssertEqual(found("s", in: [list(["Site"]), list(["Safari"], recent: ["Safari"])]), ["Safari", "Site"])
    }

    func testMorePicksWinAcrossListsAndEachPickBeatsAnEarlierList() {
        let lists = [list(["Site", "Sun"], recent: ["Sun"]), list(["Safari"], recent: ["Safari", "Safari"])]

        XCTAssertEqual(found("s", in: lists), ["Safari", "Sun", "Site"])
    }

    func testALatePickOutweighsManyOldOnes() {
        let recent = ["Slack"] + Array(repeating: "Mess", count: 29) + Array(repeating: "Safari", count: 5)

        XCTAssertEqual(titles("s", in: ["Safari", "Slack"], recent: recent), ["Slack", "Safari"])
    }

    func testAListAfterTheFirstWithNoPickGivesAtMostItsLimit() {
        let lists = [list(["Spot", "Star", "Stop"]), list(["Sa", "Sb", "Sc"]), list(["Sd", "Se", "Sf"], recent: ["Sf"])]

        XCTAssertEqual(SearchQuery(text: "s").matching(in: lists, unpickedLimit: 2).map(\.item.title), ["Sf", "Spot", "Star", "Stop", "Sa", "Sb", "Sd", "Se"])
    }

    func testALimitKeepsTheBestMatchesOfAllLists() {
        let lists = [list(["Spot", "Star", "Stop", "Sun"]), list(["Sa", "Sb", "Sc"], recent: ["Sc", "Sb"]), list(["Sd", "Se", "Sf"], recent: ["Sf"])]
        let all = SearchQuery(text: "s").matching(in: lists, unpickedLimit: 2).map(\.item.title)

        for limit in [1, 3, 5] {
            XCTAssertEqual(SearchQuery(text: "s").matching(in: lists, unpickedLimit: 2, limit: limit).map(\.item.title), Array(all.prefix(limit)))
        }
    }

    func testRecentPicksKeepTheirOrderWithinAList() {
        XCTAssertEqual(found("s", in: [list(["Safari", "Slack"], recent: ["Slack", "Safari"])]), ["Slack", "Safari"])
    }

    func testAMatchTellsWhichListItCameFrom() {
        let matches = SearchQuery(text: "d").matching(in: [list(["Mail"]), list(["Docs"])])

        XCTAssertEqual(matches.map(\.list), [1])
    }

    func testAnEmptySearchOfSeveralListsKeepsListOrder() {
        XCTAssertEqual(found("", in: [list(["Docs"]), list(["Apps"])]), ["Docs", "Apps"])
    }

    func testATitleMatchOfThePersonsListBeatsABetterTitleMatchOfALaterGroup() {
        let lists = [list(["Openspot"]), list(["Openspot: github"]), list(["Open"])]

        XCTAssertEqual(SearchQuery(text: "open").matching(in: lists, groups: [1, 0, 2]).map(\.item.title), ["Openspot: github", "Openspot", "Open"])
    }

    func testATitleMatchOfALaterGroupBeatsADetailsMatchOfThePersonsList() {
        let lists = [ItemList(items: [item("GitHub", subtitle: "openspot.ai")]), list(["Openspot"])]

        XCTAssertEqual(SearchQuery(text: "openspot").matching(in: lists, groups: [0, 1]).map(\.item.title), ["Openspot", "GitHub"])
    }

    func testTypingOnKeepsTheOrderOfTheRowsOnScreen() {
        var search = PanelSearch()
        let lists = [list(["Openspot: github"]), list(["Open Openspot", "Open a fix", "Open"])]
        let shown = { (text: String) in search.matching(SearchQuery(text: text), in: lists, groups: [0, 2], unpickedLimit: 2).map(\.item.title) }

        XCTAssertEqual(shown("ope"), ["Openspot: github", "Open Openspot", "Open a fix"])
        XCTAssertEqual(shown("open"), ["Openspot: github", "Open Openspot", "Open a fix"])
    }

    func testDeletingALetterRanksTheRowsAfresh() {
        var search = PanelSearch()
        let lists = [list(["Open Openspot", "Open"])]

        XCTAssertEqual(search.matching(SearchQuery(text: "open"), in: lists).map(\.item.title), ["Open", "Open Openspot"])
        XCTAssertEqual(search.matching(SearchQuery(text: "ope"), in: lists).map(\.item.title), ["Open Openspot", "Open"])
    }

    func testAKeywordFindsItsItem() {
        let items = [SpotItem(title: "grinning face", run: "a", keywords: ["happy", "smile"]), item("Notes")]

        XCTAssertEqual(SearchQuery(text: "smil").matching(items).map(\.title), ["grinning face"])
    }

    func testAWordInTheTitleBeatsAKeyword() {
        let items = [SpotItem(title: "grinning face", run: "a", keywords: ["smile"]), item("smile cat")]

        XCTAssertEqual(SearchQuery(text: "smile").matching(items).map(\.title), ["smile cat", "grinning face"])
    }

    func testAKeywordBeatsASubtitle() {
        let items = [item("Mail", subtitle: "heart box"), SpotItem(title: "red", run: "b", keywords: ["heart"])]

        XCTAssertEqual(SearchQuery(text: "heart").matching(items).map(\.title), ["red", "Mail"])
    }

    func testTheGlyphFindsItsItemFirst() {
        let items = [item("arrow"), SpotItem(title: "rightwards arrow", run: "→", picture: .glyph("→")), SpotItem(title: "red heart", run: "❤️", picture: .glyph("❤️"))]

        XCTAssertEqual(SearchQuery(text: "→").matching(items).map(\.title), ["rightwards arrow"])
        XCTAssertEqual(SearchQuery(text: "❤").matching(items).map(\.title), ["red heart"])
    }

    func testACyrillicSpellingFindsALatinTitle() {
        XCTAssertEqual(titles("сафари", in: ["Notes", "Safari"]), ["Safari"])
    }

    func testATypedMatchBeatsAConvertedMatchOfTheSameRank() {
        XCTAssertEqual(titles("сафари", in: ["Safari", "Сафари"]), ["Сафари", "Safari"])
    }

    func testAConvertedQueryGetsNoLettersInOrderMatch() {
        XCTAssertEqual(titles("сфр", in: ["Safari"]), [])
    }

    func testTheFormsAreTheConvertedTexts() {
        XCTAssertEqual(SearchQuery(text: "сафари").forms, ["safari"])
        XCTAssertEqual(SearchQuery(text: "safari").forms, [])
    }
}
