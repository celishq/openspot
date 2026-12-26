import XCTest
@testable import OpenspotCore

final class ItemListTests: XCTestCase {
    func testAListThatShowsEachRowInOrderKeepsOneCopyOfThem() {
        var list = ItemList(items: (0..<500).map { SpotItem(title: "Row \($0)", run: "\($0)") })
        XCTAssertEqual(list.shown.withUnsafeBufferPointer(\.baseAddress), list.all.withUnsafeBufferPointer(\.baseAddress))

        list.search("Row 1")
        list.search("")
        XCTAssertEqual(list.shown.withUnsafeBufferPointer(\.baseAddress), list.all.withUnsafeBufferPointer(\.baseAddress))
    }

    func testAPastedLinkFindsTheItemThatHoldsItWithOrWithoutTrackingWords() {
        func item(_ title: String, _ url: String) -> SpotItem {
            SpotItem(title: title, run: title, fields: [TextBlock.Field(key: "url", value: url)])
        }
        var list = ItemList(items: [item("Lamp", "https://shop.example/p?id=1"), item("Rug", "https://shop.example/p?id=2")])

        for link in ["https://shop.example/p?id=1", "https://www.shop.example/p/?id=1&utm_source=mail&gclid=7", "http://Shop.example/p?id=1"] {
            list.search(link)
            XCTAssertEqual(list.shown.map(\.title), ["Lamp"], link)
            XCTAssertEqual(list.selectedItem?.title, "Lamp", link)
        }
        for link in ["https://shop.example/p?id=3", "https://shop.example/p", "https://shop.example/P?id=1"] {
            list.search(link)
            XCTAssertEqual(list.shown.map(\.title), [], link)
        }
        list.search("rug")
        XCTAssertEqual(list.shown.map(\.title), ["Rug"])
    }

    func testAPointInTheLinesFindsTheRowUnderItPastEachSectionTitle() {
        let list = ItemList(items: [
            SpotItem(title: "One", run: "1", section: "Today"),
            SpotItem(title: "Two", run: "2", section: "Today"),
            SpotItem(title: "Three", run: "3", section: "Later")
        ])
        let step = SpotTokens.listRow + SpotTokens.listRowGap
        let title = SpotTokens.listSection + SpotTokens.listRowGap

        XCTAssertNil(list.scrollingRows.item(at: title / 2))
        XCTAssertEqual(list.scrollingRows.item(at: title + 1)?.run, "1")
        XCTAssertEqual(list.scrollingRows.item(at: title + step + 1)?.run, "2")
        XCTAssertNil(list.scrollingRows.item(at: title + 2 * step + 1))
        XCTAssertEqual(list.scrollingRows.item(at: 2 * title + 2 * step + 1)?.run, "3")
        XCTAssertNil(list.scrollingRows.item(at: title + step - SpotTokens.listRowGap / 2))
        XCTAssertNil(list.scrollingRows.item(at: 9 * step))
    }

    func testAListWhoseSearchTurnsOffHoldsNoTextAndFindsNothing() {
        var list = ItemList(items: [SpotItem(title: "Apple", run: "a"), SpotItem(title: "Banana", run: "b")])
        list.beginFinding("ap")

        list.take(search: .off)

        XCTAssertEqual(list.query, "")
        XCTAssertFalse(list.isFinding)
        XCTAssertEqual(list.shown.map(\.run), ["a", "b"])
        XCTAssertFalse(list.search("ap"))
        list.take(search: .local)
        XCTAssertEqual(list.query, "")
    }

    func testAListKeepsItsTextWhenItsSearchMovesToTheScript() {
        var list = ItemList(items: [SpotItem(title: "Apple", run: "a")])
        list.search("ap")

        list.take(search: .script)

        XCTAssertEqual(list.query, "ap")
        XCTAssertTrue(list.isWaiting)
    }

    func testAnAnswerThatComesAfterItsSearchFailedStillLands() {
        var list = ItemList(items: [SpotItem(title: "Apple", run: "a")], search: .script)
        list.search("ap")
        let landed = list.landedSearches

        list.stopWaiting(for: "ap")
        XCTAssertFalse(list.isWaiting)
        XCTAssertEqual(list.landedSearches, landed)

        list.answer([SpotItem(title: "Apricot", run: "b")], to: "ap")
        XCTAssertEqual(list.landedSearches, landed + 1)
        list.answer([SpotItem(title: "Apex", run: "c")], to: "ap")
        XCTAssertEqual(list.landedSearches, landed + 1)
    }

    func testAListWhoseSearchTurnsOffWhileItWaitsNoLongerWaits() {
        var list = ItemList(items: [SpotItem(title: "Apple", run: "a")], search: .script)
        list.search("ap")
        XCTAssertTrue(list.isSearching)

        list.take(search: .off)

        XCTAssertFalse(list.isWaiting)
        XCTAssertFalse(list.isSearching)
    }

    func testTextOfTheOpenerWaitsWithoutNarrowingTheRows() {
        var list = ItemList(items: [SpotItem(title: "Apple", run: "a"), SpotItem(title: "Banana", run: "b")], search: .script)

        list.search("ap", narrows: false)

        XCTAssertTrue(list.isWaiting)
        XCTAssertFalse(list.isSearching)
        XCTAssertEqual(list.shown.map(\.run), ["a", "b"])
    }

    func testRowsFoundForOlderTextAreDroppedWhileNewerTextIsFound() {
        var list = ItemList(items: [SpotItem(title: "Apple", run: "a"), SpotItem(title: "Banana", run: "b")])
        let landed = list.landedSearches
        list.beginFinding("a")
        let older = list.found()
        list.beginFinding("ap")
        let newer = list.found()

        list.take(older)

        XCTAssertEqual(list.shown.map(\.run), ["a", "b"])
        XCTAssertEqual(list.landedSearches, landed)
        list.take(newer)
        XCTAssertEqual(list.shown.map(\.run), ["a"])
        XCTAssertEqual(list.landedSearches, landed + 1)
    }

    func testOnlyASearchThatNarrowsWhileItWaitsSaysItIsSearching() {
        var slow = ItemList(search: .script)
        var fast = ItemList(search: .script)

        slow.search("asd")
        fast.search("asd", narrows: false)

        XCTAssertTrue(slow.isSearching)
        XCTAssertTrue(fast.isWaiting)
        XCTAssertFalse(fast.isSearching)
        var local = ItemList(items: items("Safari"))
        local.search("s")
        XCTAssertFalse(local.isWaiting)
    }

    func testEachNewSearchLandsOnceWhenItsRowsShow() {
        var local = ItemList(items: items("Safari", "Slack"))
        local.search("s")
        local.search("sa")
        local.search("sa")
        local.search("")

        var script = ItemList(search: .script)
        script.search("s")
        let waiting = script.landedSearches
        script.answer(items("Safari"), to: "x")
        script.answer(items("Safari"), to: "s")
        script.answer(items("Safari", "Slack"), to: "s")

        XCTAssertEqual(local.landedSearches, 3)
        XCTAssertEqual(waiting, 0)
        XCTAssertEqual(script.landedSearches, 1)
    }

    func testTheSameItemsAgainTakeNoNewWork() {
        let rows = (0..<6000).map { SpotItem(title: "Ключ настройки \($0)", subtitle: "Системные настройки", run: "\($0)", keywords: ["громкость", "звук", "экран"]) }
        var list = ItemList(items: rows)

        let again = list.ready(rows, search: list.search)
        list.replace(again)

        XCTAssertNil(again.index)
        XCTAssertEqual(list.shown.count, 6000)
    }

    func testRowsReadiedFromTheRowsOfAListReplaceThemAsAnAnswerDoes() {
        var list = ItemList(items: items("Safari", "Slack"))
        list.search("s")
        var answered = list

        list.replace(list.ready(items("Signal", "Notes", "Safari"), search: .local))
        answered.replace(items("Signal", "Notes", "Safari"))

        XCTAssertEqual(list, answered)
        XCTAssertEqual(Set(list.shown.map(\.title)), ["Signal", "Notes", "Safari"])
    }

    func testRowsReadiedFromRowsThatTheListNoLongerHoldsAreComparedAgain() {
        var list = ItemList(items: items("Safari"))
        let readied = list.ready(items("Slack"), search: .local)

        list.replace(items("Notes"))
        list.replace(readied)

        XCTAssertEqual(list.shown.map(\.title), ["Slack"])
        XCTAssertEqual(list, ItemList(items: items("Slack")))
    }

    func testTheSameRowsReadiedLeaveTheListAsItWas() {
        var list = ItemList(items: items("Safari", "Slack"))
        list.move(by: 1)
        let before = list

        list.replace(list.ready(items("Safari", "Slack"), search: .local))

        XCTAssertEqual(list, before)
    }

    func testTypingAndDeletingShowsTheRowsOfAFreshSearch() {
        let emoji = [
            SpotItem(title: "Smiling Face", run: "1", picture: .glyph("😊"), keywords: ["happy", "smile"]),
            SpotItem(title: "Simple Mail", subtitle: "Send messages", run: "2"),
            SpotItem(title: "Small Icons", subtitle: "System Settings › Dock", run: "3", keywords: ["size"]),
            SpotItem(title: "Cat Face", run: "4", picture: .glyph("🐱"), keywords: ["pet", "smile"]),
            SpotItem(title: "Screen Mirroring", run: "5")
        ]
        let cases: [(rows: [SpotItem], texts: [String])] = [
            (emoji, ["s", "sm", "smi", "smil", "smile", "smil", "smi", "sm", "s", "", "s", "sm", "sm ", "sm i", "sm", "c", "ca", "cat f", "ca", ""]),
            (items(["axbxc", "abc", "Abacus", "cab", "a b c", "xabcx", "Notes"]), ["a", "ab", "abc", "abc ", "abc b"])
        ]

        for (rows, texts) in cases {
            var list = ItemList(items: rows)
            for text in texts {
                list.search(text)
                var fresh = ItemList(items: rows)
                fresh.search(text)
                XCTAssertEqual(list.shown.map(\.run), fresh.shown.map(\.run), text)
            }
        }
    }

    func testAPickRanksAgainForTheSameText() {
        var list = ItemList(items: items("Safari", "Slack"))
        list.search("s")
        list.search("sl")
        list.search("s")
        XCTAssertEqual(list.shown.map(\.title), ["Safari", "Slack"])

        list.remember(SpotItem(title: "Slack", run: "Slack"))

        XCTAssertEqual(list.shown.map(\.title), ["Slack", "Safari"])
    }

    func testAListThatLearnsTheScriptSearchesWaitsForAnAnswerToItsText() {
        var list = ItemList(items: [SpotItem(title: "Notes", run: "n"), SpotItem(title: "Mail", run: "m")])
        list.search("no")
        XCTAssertEqual(list.shown.map(\.title), ["Notes"])

        list.take(search: .script)

        XCTAssertTrue(list.isWaiting)
        XCTAssertEqual(list.shown.map(\.title), ["Notes"])
    }

    func testAScriptSearchShowsTheRowsOnHandThatHoldTheTextInTheirOrderUntilItsAnswer() {
        var list = ItemList(items: items("Safari", "Notes", "Slack"), search: .script)

        list.search("a")
        let typed = list.shown.map(\.title)
        list.search("az")
        let none = list.shown.map(\.title)
        list.answer(items("Sz old"), to: "az")

        XCTAssertEqual(typed, ["Safari", "Slack"])
        XCTAssertEqual(none, typed)
        XCTAssertEqual(list.shown.map(\.title), ["Sz old"])
    }

    func testAClearOfAScriptSearchShowsEveryRowOfTheEmptyTextAtOnce() {
        var list = ItemList(search: .script)
        list.replace(items("Safari", "Notes", "Slack"))
        list.search("note")
        list.answer(items("Notes", "Notes old"), to: "note")

        list.search("")
        let cleared = list.shown.map(\.title)
        list.search("sa")

        XCTAssertEqual(cleared, ["Safari", "Notes", "Slack"])
        XCTAssertEqual(list.shown.map(\.title), ["Safari"])
    }

    private func items(_ titles: String...) -> [SpotItem] {
        items(titles)
    }

    private func items(_ titles: [String]) -> [SpotItem] {
        titles.map { SpotItem(title: $0, run: $0) }
    }

    func testALoadStaysUntilItsAnswerAndASearchDoesNotEndIt() {
        var list = ItemList()

        list.beginLoading()
        list.search("a")
        XCTAssertTrue(list.isLoading)

        list.replace(items("Safari"))
        XCTAssertFalse(list.isLoading)
        XCTAssertFalse(list.hasFailed)
    }

    func testAFailedLoadSaysSoUntilTheNextAnswer() {
        var list = ItemList()

        list.beginLoading()
        list.loadFailed()
        XCTAssertFalse(list.isLoading)
        XCTAssertTrue(list.hasFailed)

        list.beginLoading()
        XCTAssertFalse(list.hasFailed)
    }

    func testALongerCyrillicSearchStillFindsALatinTitle() {
        var list = ItemList(items: items("Safari", "Notes"))

        list.search("са")
        list.search("саф")

        XCTAssertEqual(list.shown.map(\.title), ["Safari"])
    }

    func testTheSelectionStaysOnItsItemOrInRange() {
        let cases: [(name: String, items: [String], move: Int, fresh: [String]?, title: String?, index: Int)] = [
            ("each item shows before a search", ["Safari", "Notes"], 0, nil, "Safari", 0),
            ("an empty list selects nothing", [], 0, nil, nil, 0),
            ("a move stops at the first item", ["A", "B"], -1, nil, "A", 0),
            ("a move stops at the last item", ["A", "B"], 5, nil, "B", 1),
            ("fresh items keep the selected item", ["B", "C"], 1, ["A", "B", "C"], "C", 2),
            ("a selection at the top stays at the top", ["B", "C"], 0, ["A", "B", "C"], "A", 0),
            ("fresh items without the selected item stay in range", ["A", "B", "C"], 2, ["A", "B"], "B", 1)
        ]

        for (name, titles, move, fresh, title, index) in cases {
            var list = ItemList(items: items(titles))
            list.move(by: move)
            if let fresh { list.replace(items(fresh)) }

            XCTAssertEqual(list.selectedItem?.title, title, name)
            if title != nil { XCTAssertEqual(list.selected, index, name) }
        }
        XCTAssertEqual(ItemList(items: items("Safari", "Notes")).shown.map(\.title), ["Safari", "Notes"])
    }

    func testASearchFiltersAndSelectsTheBestMatch() {
        var list = ItemList(items: items("Safari", "Notes", "Numbers"))
        list.move(by: 1)

        list.search("nu")

        XCTAssertEqual(list.shown.map(\.title), ["Numbers"])
        XCTAssertEqual(list.selected, 0)
    }

    func testTheSameTextKeepsTheSelection() {
        var list = ItemList(items: items("Notes", "Numbers"))
        list.search("n")
        list.move(by: 1)

        XCTAssertFalse(list.search("n"))

        XCTAssertEqual(list.selectedItem?.title, "Numbers")
    }

    func testNewTextReportsTheChange() {
        var list = ItemList(items: items("Notes"))

        XCTAssertTrue(list.search("n"))
    }

    func testSelectingTheFirstRowKeepsTheSearch() {
        var list = ItemList(items: items("Notes", "Numbers"))
        list.search("n")
        list.move(by: 1)

        list.selectFirst()

        XCTAssertEqual(list.query, "n")
        XCTAssertEqual(list.selected, 0)
    }

    func testSelectsARunWhenItIsShown() {
        var list = ItemList(items: items("A", "B", "C"))

        list.select(run: "C")
        XCTAssertEqual(list.selectedItem?.title, "C")

        list.select(run: "missing")
        XCTAssertEqual(list.selectedItem?.title, "C")
    }

    func testASearchElsewhereLeavesTheSearchOfTheListAlone() {
        var list = ItemList(items: items("Safari", "Notes"), recent: [])
        list.search("note")

        XCTAssertEqual(SearchQuery(text: "saf").matching(in: [list]).map(\.item.title), ["Safari"])
        XCTAssertEqual(list.shown.map(\.title), ["Notes"])
    }

    func testALiveListShowsWhatTheSpotAnswersWithoutFilteringIt() {
        var list = ItemList(search: .script)
        list.search("rep")

        list.answer(items("Annual", "Report"), to: "rep")

        XCTAssertEqual(list.shown.map(\.title), ["Annual", "Report"])
    }

    func testALiveListDropsAnAnswerToAnOlderSearch() {
        var list = ItemList(search: .script)
        list.search("re")
        list.search("rep")

        list.answer(items("Old"), to: "re")

        XCTAssertEqual(list.shown, [])
        XCTAssertTrue(list.isWaiting)
    }

    func testALiveListKeepsItsRowsWhileItWaits() {
        var list = ItemList(search: .script)
        list.search("re")
        list.answer(items("Report"), to: "re")

        list.search("rep")

        XCTAssertEqual(list.shown.map(\.title), ["Report"])
        XCTAssertTrue(list.isWaiting)
    }

    private func panel(_ count: Int, perLine: Int) -> ItemList {
        var list = ItemList(items: (0..<count).map { SpotItem(title: "\($0)", run: "\($0)") })
        list.take(perLine: perLine)
        return list
    }

    func testAJumpAlongALineStopsAtItsFirstAndItsLastItem() {
        var list = panel(10, perLine: 4)
        list.move(by: 5)

        list.move(by: 1, toEdge: true)
        let end = list.selected
        list.move(by: -1, toEdge: true)
        let start = list.selected
        list.move(by: 3)
        list.moveLine(by: 1)
        list.move(by: 1, toEdge: true)

        XCTAssertEqual(end, 7)
        XCTAssertEqual(start, 4)
        XCTAssertEqual(list.selected, 9)
    }

    func testAJumpUpOrDownKeepsThePlaceInTheLine() {
        var list = panel(10, perLine: 4)
        list.move(by: 5)

        list.moveLine(by: -1, toEdge: true)
        let top = list.selected
        list.moveLine(by: 1, toEdge: true)
        let bottom = list.selected
        list.move(by: -6)
        list.moveLine(by: 1, toEdge: true)

        XCTAssertEqual(top, 1)
        XCTAssertEqual(bottom, 9)
        XCTAssertEqual(list.selected, 9)
    }

    func testAKeyUpOrDownKeepsThePlaceInTheLine() {
        let cases: [(name: String, count: Int, perLine: Int, start: Int, line: Int, selected: Int)] = [
            ("a key down keeps the place", 10, 4, 1, 1, 5),
            ("a key down to a short line takes its last item", 10, 4, 7, 1, 9),
            ("a key stops at the first line", 10, 4, 2, -1, 2),
            ("a key stops at the last line", 10, 4, 9, 1, 9),
            ("one item per line moves down as a list", 3, 1, 0, 1, 1),
            ("one item per line moves up as a list", 3, 1, 1, -1, 0)
        ]

        for (name, count, perLine, start, line, selected) in cases {
            var list = panel(count, perLine: perLine)
            list.move(by: start)
            list.moveLine(by: line)

            XCTAssertEqual(list.selected, selected, name)
        }
    }

    func testARememberedPickComesFirstAndLeadsTheRecentList() {
        var list = ItemList(items: items("A", "B", "C"), recent: ["A"])

        list.remember(SpotItem(title: "C", run: "C"))

        XCTAssertEqual(list.recent, ["C", "A"])
        XCTAssertEqual(list.shown.map(\.title), ["C", "A", "B"])
    }

    func testEachPickCountsSoTheMostPickedComesFirst() {
        var list = ItemList(items: items("A", "B", "C"), recent: ["A", "A"])

        list.remember(SpotItem(title: "C", run: "C"))

        XCTAssertEqual(list.recent, ["C", "A", "A"])
        XCTAssertEqual(list.shown.map(\.title), ["A", "C", "B"])
    }

    func testTheRecentListHasALimit() {
        var list = ItemList()

        for number in 0..<150 { list.remember(SpotItem(title: "\(number)", run: "\(number)")) }

        XCTAssertEqual(list.recent.count, ItemList.recentLimit)
        XCTAssertEqual(list.recent.first, "149")
    }

    func testTypingMakesNoPickWeightsAndAPickMakesThemOnce() {
        var list = ItemList(items: items("Safari", "Slack", "Notes"), recent: ["Slack"])
        var search = PanelSearch()
        let ranks = SearchRanks()

        SearchRanks.$meter.withValue(ranks) {
            for text in ["s", "sa", "saf", "sl", "s"] {
                list.search(text)
                _ = search.matching(SearchQuery(text: text), in: [list])
            }
            XCTAssertEqual(ranks.weights, 0)
            list.remember(list.all[0])
        }

        XCTAssertEqual(ranks.weights, 1)
        XCTAssertEqual(list.shown.map(\.title), ["Safari", "Slack", "Notes"])
    }

    func testAFindBuildsTheRowsItShowsSoThatTakingItCopiesNone() {
        var list = ItemList(items: items("Safari", "Slack", "Notes"))
        var landed = list
        XCTAssertTrue(list.beginFinding("s"))
        XCTAssertTrue(landed.beginFinding("s"))

        list.take(list.found())
        landed.landFinding()

        XCTAssertEqual(list.shown.map(\.title), ["Safari", "Slack", "Notes"])
        XCTAssertEqual(list, landed)
    }

    func testAPointInEachGroupOfRowsFindsTheRowOfThatGroup() {
        let list = ItemList(items: [
            SpotItem(title: "Key", run: "key", pin: .top), SpotItem(title: "Apple", run: "apple", section: "Fruit"),
            SpotItem(title: "Types", run: "types", pin: .bottom), SpotItem(title: "Share", run: "share", pin: .bottom)
        ])
        let step = SpotTokens.listRow + SpotTokens.listRowGap

        XCTAssertEqual(list.topRows.item(at: 1)?.run, "key")
        XCTAssertNil(list.topRows.item(at: step + 1))
        XCTAssertEqual(list.bottomRows.item(at: 1)?.run, "types")
        XCTAssertNil(list.bottomRows.item(at: step - SpotTokens.listRowGap / 2))
        XCTAssertEqual(list.bottomRows.item(at: step + 1)?.run, "share")
        XCTAssertNil(list.scrollingRows.item(at: 1))
    }

    func testTheSectionOfAPinnedRowTakesNoRoom() {
        let row = SpotItem(title: "Apple", run: "apple")
        let plain = ItemList(items: [row, SpotItem(title: "Share", run: "share", pin: .bottom)])
        let sectioned = ItemList(items: [row, SpotItem(title: "Share", run: "share", pin: .bottom, section: "More")])

        XCTAssertEqual(sectioned.lines, plain.lines)
    }

    func testASearchKeepsThePinnedRowsAroundTheRowsThatScroll() {
        var list = ItemList(items: [
            SpotItem(title: "Key", run: "key", pin: .top), SpotItem(title: "Apple", run: "apple", file: "/apple.txt"),
            SpotItem(title: "Bell", run: "bell"), SpotItem(title: "Quit", run: "quit", pin: .bottom)
        ])

        list.search("be")

        XCTAssertEqual(list.topRows.items.map(\.run), ["key"])
        XCTAssertEqual(list.scrollingRows.items.map(\.run), ["bell"])
        XCTAssertEqual(list.bottomRows.items.map(\.run), ["quit"])
        XCTAssertFalse(list.hasFiles)
        XCTAssertTrue(list.setsApart)
        list.search("ap")
        XCTAssertTrue(list.hasFiles)
    }

    func testARowThatLeavesHidesAtOnceSelectsTheRowInItsPlaceAndComesBackSelected() {
        var list = ItemList(items: [SpotItem(title: "A", run: "a"), SpotItem(title: "B", run: "b"), SpotItem(title: "C", run: "c"), SpotItem(title: "Share", run: "share", pin: .bottom)])
        list.select(run: "b")

        list.leave(run: "b")
        XCTAssertEqual(list.shown.map(\.run), ["a", "c", "share"])
        XCTAssertEqual(list.selectedItem?.run, "c")
        list.leave(run: "c")
        XCTAssertEqual(list.selectedItem?.run, "a")
        list.search("b")
        XCTAssertFalse(list.shown.contains { $0.run == "b" })
        list.search("")

        list.comeBack(run: "b")
        XCTAssertEqual(list.shown.map(\.run), ["a", "b", "share"])
        XCTAssertEqual(list.selectedItem?.run, "b")
    }

    func testARowThatLeavesStaysHiddenInNewRowsUntilItsActionRuns() {
        let items = [SpotItem(title: "A", run: "a"), SpotItem(title: "B", run: "b")]
        var list = ItemList(items: items)
        list.leave(run: "b")

        list.replace(items + [SpotItem(title: "C", run: "c")])
        XCTAssertEqual(list.shown.map(\.run), ["a", "c"])

        list.endLeave(run: "b")
        XCTAssertEqual(list.shown.map(\.run), ["a", "c"])
        list.replace(list.shown + [items[1]])
        XCTAssertEqual(list.shown.map(\.run), ["a", "c", "b"], "a row whose action failed is back")
    }

    func testASearchThatFindsNothingHidesThePinnedRowsOnlyWhenTheNewActionTakesItsText() {
        let action = CommandAction(id: "new", title: "Add wish")
        let items = [SpotItem(title: "Apple", run: "apple"), SpotItem(title: "Share list", run: "share", pin: .bottom)]
        var makes = ItemList(items: items)
        makes.take(new: action, takesText: true)
        var opens = ItemList(items: items)
        opens.take(new: action)

        makes.search("https://shop.example/x")
        opens.search("https://shop.example/x")

        XCTAssertEqual(makes.shown.map(\.run), [])
        XCTAssertTrue(makes.bottomRows.isEmpty)
        XCTAssertEqual(opens.shown.map(\.run), ["share"])
        makes.search("share")
        XCTAssertEqual(makes.shown.map(\.run), ["share"])
        makes.search("app")
        XCTAssertEqual(makes.shown.map(\.run), ["apple", "share"])
    }

    func testAnItemThatTheSearchHidesIsRevealedByAClearedSearchAndOneInSightKeepsIt() {
        var list = ItemList(items: [SpotItem(title: "Apple", run: "a"), SpotItem(title: "Banana", run: "b")])
        list.search("app")

        XCTAssertTrue(list.reveal(run: "a"))
        XCTAssertEqual(list.query, "app")
        XCTAssertFalse(list.reveal(run: "gone"))
        XCTAssertEqual(list.query, "app")
        XCTAssertTrue(list.reveal(run: "b"))
        XCTAssertEqual(list.query, "")
        XCTAssertEqual(list.selectedItem?.run, "b")
    }
}
