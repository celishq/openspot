import XCTest
@testable import OpenspotCore

@MainActor
final class PanelSearchTests: PanelCase {
    private func showCards() async throws {
        try script("alpha", toml: "title = 'Alpha'", "true")
        try script("beta", toml: "title = 'Beta'", "true")
        await openPanel()
    }

    private var shown: [String] {
        model.visible.map(\.id)
    }

    func testANewlineInTheFieldStaysInTheText() async throws {
        try await showCards()

        model.search("hello\nworld\r\nagain")

        XCTAssertEqual(model.searchText, "hello\nworld\r\nagain")
    }

    func testOnlyATextThatIsAWholeLinkIsTheLinkOfTheField() async throws {
        try await showCards()

        model.search("https://shop.example/a-long-product-name/")
        XCTAssertEqual(model.searchLink, "https://shop.example/a-long-product-name/")

        model.search("a long search of words that go past the field")
        XCTAssertNil(model.searchLink)
        model.search("see https://shop.example/a")
        XCTAssertNil(model.searchLink)
    }

    func testANewlineRanksAsASpace() async throws {
        try await showCards()

        model.search("al\n")

        XCTAssertEqual(shown, ["alpha"])
        XCTAssertEqual(SearchQuery(text: "milk\nbread", layouts: []).text, "milk bread")
    }

    func testAFieldOfOnlyNewlinesShowsThePanel() async throws {
        try await showCards()

        model.search("\n\n")

        XCTAssertEqual(model.searchPane.content, .cards)
    }

    func testAKeyRanksTheSpotsOnceAndShowsThemBeforeTheSetterReturns() async throws {
        try await showCards()
        let ranks = SearchRanks()

        SearchRanks.$meter.withValue(ranks) { model.query = "al" }

        XCTAssertEqual(shown, ["alpha"])
        XCTAssertEqual(ranks.count, 1)
    }

    func testASpotThatListsWantIsAskedOnceWhenItsRowsFirstShowInEachPanelOpen() async throws {
        let log = folder.appendingPathComponent("wants")
        try script("tabs", toml: "title = 'Tabs'\nplaces = ['card', 'search']\n\(TestSpot.sheet)\n\"openspot.spot.want\" = true", "\(TestSpot.input("event")) >> '\(log.path)'\nprintf 'item=current\\ntitle=Snooze Current Tab\\n'")
        try script("other", toml: "title = 'Other'\nplaces = ['card', 'search']", "printf 'item=x\\ntitle=Snore\\n'")
        await model.reload()
        let wants = { ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").filter { $0 == "openspot.spot.want" }.count }
        showPanel()

        model.query = "snooze"
        try await wait("the want") { wants() == 1 }
        model.query = "snooze c"
        model.query = "snooze cu"
        try await wait("the rows") { self.shown.contains { $0.hasPrefix("tabs") } }
        XCTAssertEqual(wants(), 1)
        model.panelWillHide()
        model.panelDidHide()
        model.panelWillShow()
        model.query = "snooze"

        try await wait("the next want") { wants() == 2 }
    }

    func testASpotPlacedOnlyInTheSearchHasNoCardIsNotFoundByItsNameButItsRowsAre() async throws {
        try script("panes", toml: "title = 'System Settings'\nplaces = ['search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=sound\\ntitle=Sound Settings\\n'")
        await openPanel()

        XCTAssertEqual(model.entries.first { $0.id == "panes" }?.wantsPanel, false)
        XCTAssertFalse(model.panelSpots().contains { $0.id == "panes" })
        model.query = "settings"

        try await wait("the row") { self.shown.contains("panes\nsound") }
        XCTAssertFalse(shown.contains("panes"))
    }

    func testASourceAheadInTheOrderLeadsASpotFoundByItsName() async throws {
        try script("windows", toml: "title = 'Windows'", "true")
        try script("links", toml: "title = 'Links'\nplaces = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=dl\\ntitle=Downloads\\n'")
        await openPanel()
        model.changeSearch(.order(["links", "*"]))

        model.query = "dow"

        try await wait("both") { self.shown.contains("links\ndl") && self.shown.contains("windows") }
        XCTAssertEqual(shown.filter { $0 == "links\ndl" || $0 == "windows" }, ["links\ndl", "windows"])
        XCTAssertEqual(model.searchPane.sources.map(\.id), ["links", "openspot/spots", "openspot/settings"])
    }

    func testTheAnswersAfterTheStarFollowTheSearchOrder() async throws {
        for id in ["aa", "zz"] {
            try script(id, toml: "title = '\(id)'\n[on]\nsearch = true", #"text=$(\#(TestSpot.input("query"))); printf 'item=%s\ntitle=%s\n' "$text" "$text""#)
        }
        await model.reload()
        model.changeSearch(.order(["*", "zz", "aa"]))
        showPanel()

        model.query = "qx"

        try await wait("both answers") { self.shown.contains("aa\nqx") && self.shown.contains("zz\nqx") }
        XCTAssertEqual(shown.filter { $0.hasSuffix("\nqx") }, ["zz\nqx", "aa\nqx"])
    }

    func testAStarInTheSearchOrderStandsForEachSourceItDoesNotName() {
        let ids = ["apps", "links", "pulls", "openspot/settings"]

        XCTAssertEqual(SpotsModel.ordered(ids, by: ["links", "*", "openspot/settings"]), ["links", "apps", "pulls", "openspot/settings"])
        XCTAssertEqual(SpotsModel.ordered(ids, by: ["openspot/settings", "links"]), ["openspot/settings", "links", "apps", "pulls"])
    }

    func testTheSearchOrderPutsTheRowsOfAnEarlierSourceAboveABetterTitleMatchOfALaterOne() async throws {
        try script("apps", toml: "title = 'Apps'\nplaces = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=app\\ntitle=Openspot\\n'")
        try script("links", toml: "title = 'Links'\nplaces = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=link\\ntitle=Openspot: github\\n'")
        await openPanel()
        let rows = { self.shown.filter { $0.hasPrefix("apps\n") || $0.hasPrefix("links\n") }.map { String($0.prefix { $0 != "\n" }) } }

        model.changeSearch(.order(["links", "apps"]))
        model.query = "openspot"
        try await wait("both rows") { rows().count == 2 }
        XCTAssertEqual(rows(), ["links", "apps"])
        XCTAssertEqual(model.searchPane.sources.map(\.id), ["links", "apps", "openspot/spots", "openspot/settings"])

        model.changeSearch(.order(["apps", "links"]))
        try await wait("the new order") { rows() == ["apps", "links"] }
        XCTAssertEqual(model.files.config.read().search.order, ["apps", "links"])
    }

    func testATitleThatStartsWithTheQueryLeadsATitleThatHoldsItInsideFromAnEarlierSource() async throws {
        try script("start", toml: "title = 'Get started'", "true")
        try script("apps", toml: "title = 'Apps'\nplaces = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=tg\\ntitle=Telegram\\n'")
        await openPanel()
        model.changeSearch(.order(["openspot/spots", "apps"]))

        model.query = "te"

        try await wait("both") { self.shown.contains("apps\ntg") && self.shown.contains("start") }
        XCTAssertEqual(shown.filter { $0 == "apps\ntg" || $0 == "start" }, ["apps\ntg", "start"])
    }

    func testARowHeldFromTheLastKeyGivesWayToATitleThatStartsWithTheNextQuery() async throws {
        try script("start", toml: "title = 'Start'", "true")
        try script("apps", toml: "title = 'Apps'\nplaces = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=a\\ntitle=Tiny edit\\n\\nitem=b\\ntitle=Tidy entries\\n\\nitem=c\\ntitle=Tall eel\\n\\nitem=tg\\ntitle=Telegram\\n'")
        await openPanel()
        model.changeSearch(.order(["openspot/spots", "apps"]))
        let rows = { self.shown.filter { $0.hasPrefix("apps\n") } }

        model.query = "t"
        try await wait("the rows of t") { rows().count == 3 }
        model.query = "te"

        try await wait("the rows of te") { rows().first == "apps\ntg" }
    }

    func testTheSearchCommandListsOrdersAndSwitchesTheSources() async throws {
        try script("apps", toml: "title = 'Apps'\nplaces = ['card', 'search']", "printf 'item=app\\ntitle=Openspot\\n'")
        try script("links", toml: "title = 'Links'\nplaces = ['card', 'search']", "printf 'item=link\\ntitle=Openspot: github\\n'")
        await model.reload()
        takeCalls()
        let call = { (arguments: [String]) async throws -> CommandAnswer in
            let work = try XCTUnwrap(self.model.runs.api?.work(for: .test(arguments)))
            return await work()
        }

        let order = try await call(["search", "order", "links", "apps"])
        XCTAssertEqual(order.output, "The search shows Links, Apps, Spots, Settings in this order.\n")
        let off = try await call(["search", "off", "apps"])
        XCTAssertEqual(off.output, "Apps is out of the search.\n")
        let list = try await call(["search", "list"])
        XCTAssertEqual(list.output.components(separatedBy: "\n").filter { $0.hasPrefix("item=") || $0.hasPrefix("search=") }, ["item=links", "search=true", "item=apps", "search=false", "item=openspot/spots", "search=true", "item=openspot/settings", "search=true"])
        let unknown = try await call(["search", "order", "nope"])
        XCTAssertEqual(unknown.code, 1)
        XCTAssertEqual(unknown.errors, "No spot `nope` joins the search. Run `openspot search list` to see each one.\n")
    }

    func testTheSearchCommandHidesListsAndUnhidesARow() async throws {
        try script("apps", toml: "title = 'Apps'\nplaces = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=app\\ntitle=Openspot\\n'")
        await model.reload()
        takeCalls()
        let call = { (arguments: [String]) async throws -> CommandAnswer in
            let work = try XCTUnwrap(self.model.runs.api?.work(for: .test(arguments)))
            return await work()
        }
        showPanel()
        model.query = "ope"
        try await wait("the row") { self.shown.contains("apps\napp") }

        let hide = try await call(["search", "hide", "apps", "app"])
        XCTAssertEqual(hide.output, "Openspot of Apps is out of the search.\n")
        let hidden = try await call(["search", "hidden"])
        XCTAssertEqual(hidden.output.components(separatedBy: "\n").filter { $0.hasPrefix("item=") || $0.hasPrefix("spot=") }, ["item=app", "spot=apps"])
        let unhide = try await call(["search", "unhide", "apps", "app"])
        XCTAssertEqual(unhide.output, "Openspot of Apps is in the search again.\n")
        try await wait("the row again") { self.shown.contains("apps\napp") }
        let again = try await call(["search", "unhide", "apps", "app"])
        XCTAssertEqual(again.code, 1)
        XCTAssertEqual(again.errors, "No item `app` of `apps` is hidden from the search. Run `openspot search hidden` to see each one.\n")
        let unknown = try await call(["search", "hide", "nope", "app"])
        XCTAssertEqual(unknown.code, 1)
        XCTAssertEqual(unknown.errors, "No spot `nope` joins the search. Run `openspot search list` to see each one.\n")
    }

    func testASpotSwitchedOutOfTheSearchOrByItsSearchSettingShowsNoRow() async throws {
        try script("apps", toml: "title = 'Apps'\nplaces = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=app\\ntitle=Openspot\\n'")
        await model.reload()
        takeCalls()
        showPanel()
        model.query = "openspot"
        try await wait("the row") { self.shown.contains { $0.hasPrefix("apps\n") } }

        model.changeSearch(.turn("apps", isOn: false))

        try await wait("no row") { !self.shown.contains { $0.hasPrefix("apps\n") } }
        XCTAssertEqual(model.searchPane.sources.first { $0.id == "apps" }?.isOn, false)
        model.changeSearch(.turn("apps", isOn: true))
        try await wait("the row again") { self.shown.contains { $0.hasPrefix("apps\n") } }
        let work = try XCTUnwrap(model.runs.api?.work(for: .test(["setting", "set", "--spot", "apps", "search", "false"])))
        let answer = await work()
        XCTAssertEqual(answer.code, 0, answer.errors)
        try await wait("no row by the setting") { !self.shown.contains { $0.hasPrefix("apps\n") } }
    }

    func testASpotSwitchedOutOfTheSearchWhileThePanelRunsIsNoLongerFoundByItsName() async throws {
        try await showCards()
        model.search("alp")
        XCTAssertEqual(shown, ["alpha"])

        for isOn in [false, true] {
            let config = try model.files.config.change { $0.arrangement.set(isInSearch: isOn, of: "alpha") }
            model.configChanged(.spots(["alpha"]), to: config)
            XCTAssertEqual(shown, isOn ? ["alpha"] : [])
        }
    }

    func testTheSearchCommandTakesASpotWithOnlyACardOutOfTheSearchAndBack() async throws {
        try await showCards()
        takeCalls()
        let turn = { (word: String) async throws -> CommandAnswer in
            let work = try XCTUnwrap(self.model.runs.api?.work(for: .test(["search", word, "alpha"])))
            return await work()
        }
        model.search("alp")

        let off = try await turn("off")
        XCTAssertEqual(off.output, "Alpha is out of the search.\n", off.errors)
        XCTAssertEqual(shown, [])
        let on = try await turn("on")
        XCTAssertEqual(on.output, "Alpha is in the search.\n", on.errors)
        XCTAssertEqual(shown, ["alpha"])
    }

    func testAnEntryWithANewWordForACommandDiffersFromTheOneBefore() {
        let spot = Spot(id: "notes", name: "Notes", url: URL(fileURLWithPath: "/tmp"))
        var choice = SpotChoices.Choice(id: "notes")
        choice.commands = ["add": "jot"]

        XCTAssertNotEqual(SpotsModel.Entry(spot: spot, run: nil), SpotsModel.Entry(spot: spot, run: nil, choice: SpotChoices(choices: [choice])))
    }

    func testASpotWithItsItemsOutOfTheSearchIsFoundByItsNameButShowsNoItem() async throws {
        try script("apps", toml: "title = 'Apps'\nplaces = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=app\\ntitle=Openspot\\n'")
        await model.reload()
        takeCalls()
        showPanel()
        model.query = "openspot"
        try await wait("the item") { self.shown.contains("apps\napp") }

        let work = try XCTUnwrap(model.runs.api?.work(for: .test(["setting", "set", "--spot", "apps", "search-items", "false"])))
        let answer = await work()

        XCTAssertEqual(answer.code, 0, answer.errors)
        try await wait("no item") { !self.shown.contains("apps\napp") }
        model.query = "apps"
        try await wait("the spot by its name") { self.shown.contains("apps") }
    }

    func testASpotSwitchedOutOfTheSearchGivesNoAnswer() async throws {
        try script("make", toml: "title = 'Make'\n[on]\nsearch = true", #"t=$(\#(TestSpot.input("query"))); printf 'item=%s\ntitle=Make\n' "$t""#)
        try script("calc", toml: "title = 'Calc'\n[on]\nsearch = true", #"t=$(\#(TestSpot.input("query"))); printf 'item=%s\ntitle=Calc\n' "$t""#)
        await model.reload()
        model.changeSearch(.turn("make", isOn: false))
        showPanel()

        model.query = "3"

        try await wait("the answer of calc") { self.shown.contains { $0.hasPrefix("calc\n") } }
        XCTAssertFalse(shown.contains { $0.hasPrefix("make\n") })
    }

    func testASpotThatOnlyAnswersHasASwitchInTheSearchButItsRowsStayOut() async throws {
        try script("make", toml: "title = 'Make'\n[on]\nsearch = true\n\"openspot.panel.open\" = true", #"[ "$1" = search ] && printf 'item=ans\ntitle=Answer\n' || printf 'item=row\ntitle=Openspot row\n'"#)
        await openPanel()

        model.query = "openspot"

        XCTAssertEqual(model.searchPane.sources.first { $0.id == "make" }?.isOn, true)
        try await wait("the answer") { self.shown.contains("make\nans") }
        XCTAssertFalse(shown.contains("make\nrow"))
    }

    func testAHiddenRowLeavesTheSearchStaysInItsSpotAndComesBackWhenShown() async throws {
        try script("apps", toml: "title = 'Apps'\nplaces = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=app\\ntitle=Openspot\\n\\nitem=other\\ntitle=Openspot Nightly\\n'")
        try script("openers", toml: "title = 'Openers'", "true")
        await openPanel()
        model.query = "ope"
        try await wait("the rows") { self.shown.contains("apps\napp") && self.shown.contains("openers") }
        let row = SearchRow(spot: "apps", run: "app", title: "Openspot")
        let name = SearchRow(spot: "openers", title: "Openers")

        model.changeSearch(.hide(row))
        model.changeSearch(.hide(name))

        try await wait("no hidden row") { !self.shown.contains("apps\napp") && !self.shown.contains("openers") }
        XCTAssertTrue(shown.contains("apps\nother"))
        XCTAssertEqual(model.runsByID["apps"]?.list.all.map(\.run), ["app", "other"])
        XCTAssertEqual(model.files.config.read().search.hidden, [row, name])

        model.changeSearch(.unhide(row))

        try await wait("the row again") { self.shown.contains("apps\napp") }
        XCTAssertEqual(model.searchPane.hiddenSources.flatMap(\.hidden), [name])
    }

    private func menuTitles(at id: String) throws -> [String] {
        model.selection = .card(try XCTUnwrap(shown.firstIndex(of: id)))
        guard model.handleKey(ActionKey(name: "k", isCommand: true)) else { return [] }
        let titles = model.menu?.rows.map(\.title) ?? []
        model.closeMenu()
        return titles
    }

    func testTheMenuOfARowOfTheSearchHidesItAndItsToastUndoesTheHide() async throws {
        try script("apps", toml: "title = 'Apps'\nplaces = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=app\\ntitle=Openspot\\n'")
        try script("openers", toml: "title = 'Openers'", "true")
        try script("make", toml: "title = 'Make'\n[on]\nsearch = true", #"text=$(\#(TestSpot.input("query"))); printf 'item=%s\ntitle=Make\n' "$text""#)
        await openPanel()
        model.query = "ope"
        try await wait("the rows") { ["apps\napp", "openers", "make\nope"].allSatisfy(self.shown.contains) }

        XCTAssertTrue(try menuTitles(at: "openers").contains(CommandAction.hide.title))
        XCTAssertFalse(try menuTitles(at: "make\nope").contains(CommandAction.hide.title))
        XCTAssertTrue(try menuTitles(at: "apps\napp").contains(CommandAction.hide.title))

        model.selection = .card(try XCTUnwrap(shown.firstIndex(of: "apps\napp")))
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        model.pressMenu(row: try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == CommandAction.hide.title }))

        let row = SearchRow(spot: "apps", run: "app", title: "Openspot")
        try await wait("no row") { !self.shown.contains("apps\napp") }
        XCTAssertEqual(model.searchPane.hiddenSources.flatMap(\.hidden), [row])
        let toast = try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .unhide(row) })
        XCTAssertEqual(toast.note.words, "Openspot is hidden from the search.")
        model.toasts.press(toast.id)
        try await wait("the row again") { self.shown.contains("apps\napp") }
        XCTAssertEqual(model.searchPane.hiddenSources.flatMap(\.hidden), [])
    }

    func testARowOfAnOpenSheetOffersNoHide() async throws {
        try script("apps", toml: "title = 'Apps'\nplaces = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=app\\ntitle=Openspot\\n'")
        await openPanel()
        model.presentSheet(of: "apps")
        try await wait("the sheet") { self.model.openSheetID == "apps" }
        let entry = try XCTUnwrap(model.entry("apps"))

        let menu = model.actionMenu(on: SpotsModel.Target(entry: entry, item: SpotItem(title: "Openspot", run: "app")))

        XCTAssertFalse(menu?.rows.contains { $0.title == CommandAction.hide.title } ?? false)
    }

    func testASpotThatOnlyAnswersTheSearchHasNoCardAndStillAnswers() async throws {
        try script("finder", toml: "title = 'Finder in search'\n[on]\nsearch = true", "printf 'item=hit\\ntitle=Hit\\n'")
        await openPanel()

        let entry = try XCTUnwrap(model.entries.first { $0.id == "finder" })
        XCTAssertFalse(entry.spot.offers(.panel))
        XCTAssertFalse(model.arranges(entry))
        XCTAssertFalse(model.panelSpots().contains { $0.id == "finder" })
        model.query = "hit"
        try await wait("the answer") { self.shown.contains { $0.hasPrefix("finder\n") } }
    }

    func testASpotThatOnlyOffersItsActionsToOtherCardsHasNoCardAndOneThatOffersToChipsKeepsIt() async throws {
        try "#!/bin/sh\nprintf 'text=Acts\\n'\n".writeScript(to: core.appendingPathComponent("openspot.spot/acts.sh"), toml: "title = 'Acts'\n[actions.share]\ntitle = 'Share'\noffers = ['actions']")
        try script("tabs", toml: "title = 'Tabs'\n[actions.add]\ntitle = 'Add'\noffers = ['attachments']\ninputs.url = { type = 'url', required = true }", "printf 'text=Tabs\\n'")
        await openPanel()

        let entry = try XCTUnwrap(model.entries.first { $0.id == "openspot/acts" })
        XCTAssertFalse(entry.spot.offers(.panel))
        XCTAssertFalse(model.arranges(entry))
        XCTAssertEqual(entry.spot.offeredActions.map(\.action.title), ["Share"])
        let tabs = try XCTUnwrap(model.entries.first { $0.id == "tabs" })
        XCTAssertTrue(tabs.spot.offers(.panel))
    }

    func testASpotThatListsWantIsAskedOnceWhenThePanelOpensWithItsCardOnThePanel() async throws {
        let log = folder.appendingPathComponent("card-wants")
        try script("tabs", toml: "title = 'Tabs'\n\(TestSpot.sheet)\n\"openspot.spot.want\" = true", "\(TestSpot.input("event")) >> '\(log.path)'\nprintf 'text=current\\nvalue=Snooze Current Tab\\n'")
        await model.reload()
        let wants = { ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").filter { $0 == "openspot.spot.want" }.count }

        showPanel()
        try await wait("the want") { wants() == 1 }
        model.panelWillHide()
        model.panelDidHide()
        model.panelWillShow()

        try await wait("the next want") { wants() == 2 }
    }

    func testAFailedPressOfARowMarksThatRowAndNotTheSpotsCard() async throws {
        try script("tabs", toml: "title = 'Tabs'\nplaces = ['card', 'search']", "[ \"$1\" = press ] && { echo 'Ghostty is not a browser' >&2; exit 1; }\nprintf 'item=current\\ntitle=Snooze Current Tab\\nclose=false\\n'")
        await openPanel()
        model.query = "snooze current"
        try await wait("the row") { self.model.visible.contains { $0.item?.run == "current" } }
        let row = try XCTUnwrap(model.visible.first { $0.item?.run == "current" })

        model.pick(try XCTUnwrap(row.item), of: try XCTUnwrap(model.entry("tabs")))

        try await wait("the failure") { self.model.failure(of: row) != nil }
        XCTAssertEqual(model.failure(of: row), "Ghostty is not a browser")
        XCTAssertNil(model.failure(of: try XCTUnwrap(model.entry("tabs"))))
        XCTAssertEqual(host.notes, ["Ghostty is not a browser"])
    }

    func testAFailedPressWhileThePanelIsHiddenIsAToast() async throws {
        try script("tabs", toml: "title = 'Tabs'\nplaces = ['card', 'search']", "[ \"$1\" = press ] && { echo 'Ghostty is not a browser' >&2; exit 1; }\nprintf 'text=current\\nvalue=Snooze Current Tab\\n'")
        await model.reload()
        let entry = try XCTUnwrap(model.entry("tabs"))

        model.pick(SpotItem(title: "Snooze Current Tab", run: "current"), of: entry)

        try await wait("the toast") { self.host.notes == ["Ghostty is not a browser"] }
    }

    func testReturnRightAfterAKeyActsOnTheSpotsOfTheNewText() async throws {
        try await showCards()
        let ranks = SearchRanks()

        SearchRanks.$meter.withValue(ranks) {
            model.query = "bet"
            XCTAssertTrue(model.handleSearchKey(ActionKey(name: "return")))
        }

        XCTAssertEqual(shown, ["beta"])
        try await wait("the sheet of beta") { self.model.openSheetID == "beta" }
        XCTAssertEqual(ranks.count, 1)
    }

    func testAKeyWithNoCommandActsOnTheSpotsOfTheNewText() async throws {
        try await showCards()

        model.query = "bet"
        _ = model.handleKey(ActionKey(name: "\t"))

        XCTAssertEqual(shown, ["beta"])
    }

    func testClearingTheTextShowsThePanelAtOnce() async throws {
        try await showCards()
        let panel = shown

        model.query = "al"
        model.query = ""

        XCTAssertEqual(shown, panel)
    }

    private func slowAnswer(gate: URL, rows: String) throws {
        try script("make", toml: "title = 'Make'\n[on]\nsearch = true", "[ \"$1\" = search ] || exit 0\nwhile [ ! -f '\(gate.path)' ]; do sleep 0.01; done\n\(rows)")
    }

    func testAKeyWhoseOnlyRowsAreOnTheirWayKeepsTheLastRowsUntilTheyLand() async throws {
        let gate = folder.appendingPathComponent("gate")
        try slowAnswer(gate: gate, rows: "printf 'item=3\\ntitle=Make a spot\\n'")
        try await showCards()
        let panel = shown

        model.query = "3"

        XCTAssertEqual(shown, panel)
        FileManager.default.createFile(atPath: gate.path, contents: Data())
        try await wait("the late row") { self.model.visible.map(\.item?.title) == ["Make a spot"] }
    }

    func testALateRowLandsInOnePressSoTheHintComesWithIt() async throws {
        let gate = folder.appendingPathComponent("gate")
        try slowAnswer(gate: gate, rows: "printf 'item=3\\ntitle=Make a spot\\n'")
        try await showCards()
        model.query = "3"
        nonisolated(unsafe) var inPress: Bool?
        withObservationTracking { _ = model.visible } onChange: { [model] in
            MainActor.assumeIsolated { inPress = model!.pressDepth > 0 }
        }

        FileManager.default.createFile(atPath: gate.path, contents: Data())

        try await wait("the late row") { inPress != nil }
        XCTAssertEqual(inPress, true)
    }

    func testAKeyWhoseLateAnswerIsEmptyShowsNoRowsOnceItLands() async throws {
        let gate = folder.appendingPathComponent("gate")
        try slowAnswer(gate: gate, rows: "true")
        try await showCards()

        model.query = "3"
        FileManager.default.createFile(atPath: gate.path, contents: Data())

        try await wait("no rows") { self.model.visible.isEmpty }
    }

    func testASearchThatFindsNothingKeepsTheKeysOfTheFooter() async throws {
        try await showCards()

        model.query = "zzz"

        XCTAssertFalse(model.hint.text.contains("Type /"))
    }

    func testANarrowedKeyRanksOnlyTheMatchesOfTheLastKey() {
        let list = ItemList(items: items(["Safe", "Safety", "Safari"] + (0..<1000).map { "Row \($0)" }))
        var search = PanelSearch()
        _ = search.matching(SearchQuery(text: "saf", layouts: []), in: [list])

        let found = search.matching(SearchQuery(text: "safa", layouts: []), in: [list])

        XCTAssertEqual(search.rankedCount, 3)
        XCTAssertEqual(found.map(\.item.title), ["Safari"])
    }

    func testTheRowsOfAListWithSearchOffAreNotSearched() {
        let off = ItemList(items: items(["Create a new key", "Use my words"]), search: .off)
        let list = ItemList(items: items(["Safe"]))
        var search = PanelSearch()

        let found = search.matching(SearchQuery(text: "s", layouts: []), in: [off, list])

        XCTAssertEqual(found.map(\.item.title), ["Safe"])
    }

    func testAKeyThatDoesNotNarrowRanksEachItem() {
        let list = ItemList(items: items(["Safe", "Notes", "Signal"]))
        var search = PanelSearch()
        _ = search.matching(SearchQuery(text: "sa", layouts: []), in: [list])

        _ = search.matching(SearchQuery(text: "sig", layouts: []), in: [list])

        XCTAssertEqual(search.rankedCount, 3)
    }

    func testNewRowsAreSearchedWhole() {
        var list = ItemList(items: items(["Safe", "Notes"]))
        var search = PanelSearch()
        _ = search.matching(SearchQuery(text: "saf", layouts: []), in: [list])
        list.replace(items(["Safe", "Notes", "Safari"]))

        let found = search.matching(SearchQuery(text: "safa", layouts: []), in: [list])

        XCTAssertEqual(found.map(\.item.title), ["Safari"])
    }

    func testANewPickOrSearchKindRanksEachItemAgain() {
        var list = ItemList(items: items(["Safe", "Notes", "Safari"]))
        var search = PanelSearch()
        _ = search.matching(SearchQuery(text: "saf", layouts: []), in: [list])
        list.remember(list.all[2])

        let picked = search.matching(SearchQuery(text: "safa", layouts: []), in: [list])
        XCTAssertEqual(search.rankedCount, 3)
        list.take(search: .script)
        _ = search.matching(SearchQuery(text: "safar", layouts: []), in: [list])

        XCTAssertEqual(picked.map(\.item.title), ["Safari"])
        XCTAssertEqual(search.rankedCount, 3)
    }

    func testAListThatItsScriptSearchesIsFoldedOnceForAllKeys() {
        let list = ItemList(items: items(["Safe", "Notes", "Safari"]), search: .script)
        var search = PanelSearch()

        for text in ["s", "sa", "saf", "safa", "sa"] { _ = search.matching(SearchQuery(text: text, layouts: []), in: [list]) }

        XCTAssertEqual(search.indexBuilds, 1)
    }

    func testNewRowsOfAListThatItsScriptSearchesAreFoldedAgain() {
        var list = ItemList(items: items(["Safe", "Notes"]), search: .script)
        var search = PanelSearch()
        _ = search.matching(SearchQuery(text: "n", layouts: []), in: [list])
        list.answer(items(["Notes", "Numbers"]), to: "")

        let found = search.matching(SearchQuery(text: "nu", layouts: []), in: [list])

        XCTAssertEqual(found.map(\.item.title), ["Numbers"])
        XCTAssertEqual(search.indexBuilds, 2)
    }

    func testAGrowingSearchFindsWhatAFreshSearchFinds() {
        let lists = [ItemList(items: items(["axbxc", "abc", "Abacus", "cab", "a b c", "xabcx", "Notes"]), recent: ["cab"]), ItemList(items: items(["Cabinet", "Abc Store"]))]
        var search = PanelSearch()
        for text in ["a", "ab", "abc", "abc ", "abc b"] {
            let typed = search.matching(SearchQuery(text: text), in: lists)
            let fresh = SearchQuery(text: text).matching(in: lists)

            XCTAssertEqual(Set(typed.map(\.item.title)), Set(fresh.map(\.item.title)), text)
        }
    }

    private func items(_ titles: [String]) -> [SpotItem] {
        titles.map { SpotItem(title: $0, run: $0) }
    }

    private func openLateAnswers() async throws -> URL {
        let gate = folder.appendingPathComponent("gate")
        try script("late", toml: "title = 'Late'\n[on]\nsearch = true", "while [ ! -e '\(gate.path)' ]; do sleep 0.02; done; printf 'item=top\\ntitle=Top\\n'")
        try script("alpha", toml: "title = 'Alpha'", "true")
        try script("alpine", toml: "title = 'Alpine'", "true")
        await openPanel()
        model.query = "al"
        try await wait("the names") { Set(self.shown) == ["alpha", "alpine"] }
        return gate
    }

    func testARowThePersonMovedToStaysSelectedWhenAnAnswerLandsAboveIt() async throws {
        let gate = try await openLateAnswers()
        model.moveSelection(dx: 0, dy: 1)
        let chosen = try XCTUnwrap(model.selectedEntry?.id)
        XCTAssertEqual(model.selection.card, 1)

        FileManager.default.createFile(atPath: gate.path, contents: nil)
        try await wait("the answer") { self.shown.first == "late\ntop" }

        XCTAssertEqual(model.selectedEntry?.id, chosen)
    }

    func testASearchThePersonHasNotMovedInSelectsItsTopHitAsAnswersLand() async throws {
        let gate = try await openLateAnswers()
        XCTAssertEqual(model.selectedEntry?.id, shown.first)

        FileManager.default.createFile(atPath: gate.path, contents: nil)
        try await wait("the answer") { self.shown.first == "late\ntop" }

        XCTAssertEqual(model.selectedEntry?.id, "late\ntop")
    }
}
