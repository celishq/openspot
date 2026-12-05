import XCTest
@testable import OpenspotCore

@MainActor
final class SpotsModelTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!
    private var suite = ""
    private var host: FakeHost!
    private var model: SpotsModel!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-panel-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
        suite = "openspot-panel-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let host = FakeHost()
        self.host = host
        let files = AppPlaces(
            environment: ["OPENSPOT_SPOTS": spots.path, "OPENSPOT_CONFIG": folder.appendingPathComponent("config").path],
            home: folder,
            defaults: defaults
        )
        model = SpotsModel(host: host, files: files, runs: SpotRuns(stopPause: 0.2, prepare: { await host.prepare($0, glyphs: $1) }))
        host.model = model
    }

    override func tearDown() async throws {
        model.quit()
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: folder)
    }

    private var spots: URL {
        folder.appendingPathComponent("spots", isDirectory: true)
    }

    private func script(_ name: String, toml: String, _ body: String) throws {
        try TestSpot(toml: toml, body: "\(body)").write(to: spots.spotFile(name))
    }

    func testACardIsFoundByItsIDAndAnUnknownIDFindsNone() async throws {
        try script("one", toml: "title = 'One'", "")
        try script("two", toml: "title = 'Two'", "")
        try await model.reloadOnPanel()

        XCTAssertEqual(model.card(id: "two")?.spot.name, "Two")
        XCTAssertNil(model.card(id: "three"))
    }

    func testThePanelKeepsItsFocusWhileTouchIDAsksAndTakesItBackAfter() async throws {
        host.show()
        try await wait("the panel to show") { model.isShown }
        let shows = host.shows

        let allowed = await model.allows("show your account words")

        XCTAssertTrue(allowed)
        XCTAssertEqual(host.heldDuringAsks, [true])
        XCTAssertFalse(model.holdsFocus)
        XCTAssertEqual(host.focusTakes, 1)
        XCTAssertEqual(host.presents, 0)
        XCTAssertEqual(host.shows, shows)
    }

    func testAKeyThatTheAPISetsHoldsTheKeysAgainAndBuildsNoPanel() async throws {
        try script("move", toml: "title = 'Move'\n[actions.left]\ntitle = 'Left side'", ":")
        try await model.reloadOnPanel()
        let builds = model.panelBuilds
        let trigger = try XCTUnwrap(Trigger(text: "ctrl+option+l"))
        try model.files.config.assign(trigger, to: "move", act: .command("left"))

        model.configChanged(.keys, to: model.files.config.readKept())

        XCTAssertEqual(model.panelBuilds, builds)
        XCTAssertEqual(host.held.last, [GlobalKey(spot: "move", act: .command("left"), trigger: trigger)])
    }

    func testAKeyThatTheAPISetsReadsAgainASpotWhoseRowsOnlyItsSheetReads() async throws {
        let reads = folder.appendingPathComponent("reads").path
        try script("offer", toml: "title = 'Offer'\nplaces = ['panel', 'search']", "echo read >> '\(reads)'\nprintf 'item=a\\ntitle=A\\n'")
        try await model.reloadOnPanel()
        try await wait("the read of the load") { ((try? String(contentsOfFile: reads, encoding: .utf8)) ?? "") == "read\n" }
        let trigger = try XCTUnwrap(Trigger(text: "ctrl+option+l"))
        try model.files.config.assign(trigger, to: "offer", act: .command("open"))

        model.configChanged(.keys, to: model.files.config.readKept())

        try await wait("the read of the change") { ((try? String(contentsOfFile: reads, encoding: .utf8)) ?? "") == "read\nread\n" }
    }

    func testAPressReadsTheConfigOfTheLastReloadAndNotTheFile() async throws {
        try await model.reloadOnPanel()
        try model.files.config.set("fix-key", to: "cmd+shift+9")

        XCTAssertEqual(model.config.fixKey, Config(text: "").fixKey)
        await model.spotsChanged()
        XCTAssertEqual(model.config.fixKey, Config(text: "fix-key = \"cmd+shift+9\"").fixKey)
    }

    func testAChoiceThatTheAppWritesBuildsNoPanelWhenTheWatchReportsItsWrite() async throws {
        try script("one", toml: "title = 'One'", "")
        try await model.reloadOnPanel()
        model.prefer(.wide, for: "one")
        let builds = model.panelBuilds

        await model.spotsChanged()

        XCTAssertEqual(model.panelBuilds, builds)
        XCTAssertEqual(model.config.arrangement.size(of: "one"), .wide)
    }

    func testAMenuBarPlaceAndAValueThatTheAPISetsBuildNoPanelNowOrAtTheNextReload() async throws {
        try script("cups", toml: "title = 'Cups'\n[on]\nevery = 60", "printf 'item=c\\ntitle=3\\n'")
        try script("notes", toml: "title = 'Notes'", ":")
        try await model.reloadOnPanel()
        let builds = model.panelBuilds
        let entries = model.entries

        try model.files.config.showInMenuBar("cups", true)
        model.configChanged(.spots(["cups"]), to: model.files.config.readKept())
        try model.files.config.set(setting: "size", of: "cups", to: "big")
        model.configChanged(.value(spot: "cups", caller: nil), to: model.files.config.readKept())
        try await model.reloadOnPanel()

        XCTAssertEqual(model.panelBuilds, builds)
        XCTAssertEqual(model.entries, entries)
    }

    func testAFileThatChangesBesideASpotThatTheAPITurnsOnStillShowsItsCard() async throws {
        try script("cups", toml: "title = 'Cups'\n[on]\nevery = 60", "printf 'item=c\\ntitle=3\\n'")
        try await model.reloadOnPanel()
        try script("notes", toml: "title = 'Notes'", ":")
        try script("cups", toml: "title = 'Mugs'\n[on]\nevery = 60", "printf 'item=c\\ntitle=3\\n'")

        model.configChanged(.spots(["other"]), to: model.files.config.readKept())
        await model.spotsChanged()

        XCTAssertEqual(Set(model.entries.map { $0.spot.name }), ["Mugs", "Notes"])
    }

    private func openList() async throws {
        try script("list", toml: "", "printf 'item=a\\ntitle=Apple\\n\\nitem=b\\ntitle=Banana\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.transition.phase == .open && model.openSheetID == "list" && model.openItems?.shown.count == 2 }
    }

    func testASheetTakesTheLookOfItsCardOnlyWhenItsScriptDrawsTheCard() async throws {
        try script("agenda", toml: "[on]\n\"openspot.panel.open\" = true", "printf 'frame=\\nclass=gap-part\\n\\nnumber=next\\nvalue=09:30\\nclass=card:flex\\n\\nitems=list\\nclass=card:hidden\\n\\nitem=e\\nparent=list\\ntitle=Standup\\n'")
        try script("year", toml: "views = ['year.swift']\n[on]\n\"openspot.panel.open\" = true", "printf 'frame=\\nclass=gap-part card:p-0\\n\\nyear=year\\ntitle=2026\\n\\nitems=list\\nclass=card:hidden\\n\\nitem=e\\nparent=list\\ntitle=Standup\\n'")
        try script("list", toml: "[on]\n\"openspot.panel.open\" = true", "printf 'item=a\\ntitle=Apple\\n'")
        try await model.reloadOnPanel()
        model.panelWillShow()

        try await wait("the drawn cards") {
            SpotSheetCard.of("agenda", in: model)?.look?.id == "agenda" && SpotSheetCard.of("year", in: model)?.look?.id == "year"
        }
        try await wait("the list") { model.sheets["list"]?.list.shown.count == 1 }
        XCTAssertNotNil(SpotSheetCard.of("list", in: model))
        XCTAssertNil(SpotSheetCard.of("list", in: model)?.look)
    }

    func testTheCardOfAnOpenSheetKeepsItsOwnWordsWhenTheSheetShowsAHeader() async throws {
        try script("nap", toml: "title = 'Nap'\ndetail = 'Bring it back later'", "printf 'frame=\\ntitle=Type what to remember\\ndetail=Nothing to nap\\n\\nitem=a\\ntitle=Apple\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("nap")
        try await wait("the open sheet with its header") { model.openSheetID == "nap" && model.sheets["nap"]?.sheetState.title == "Type what to remember" }

        XCTAssertEqual(SpotSheetCard.of("nap", in: model)?.state.title, "Nap")
        XCTAssertEqual(SpotSheetCard.of("nap", in: model)?.state.subtitle, "Bring it back later")
    }

    func testTheDefaultConfigOrdersItsSpotsUnderThePersonsOrder() async throws {
        let added = Date(timeIntervalSince1970: 1_700_000_000)
        for name in ["a", "b", "c", "d"] {
            try script(name, toml: "title = '\(name.uppercased())'", "")
            try FileManager.default.setAttributes([.creationDate: added], ofItemAtPath: spots.spotFile(name).path)
        }
        let defaults = folder.appendingPathComponent("defaults.toml")
        try "[[spots]]\nid = \"d\"\n\n[[spots]]\nid = \"b\"\n".write(to: defaults, atomically: true, encoding: .utf8)
        let files = AppPlaces(environment: model.files.environment, home: folder, defaults: self.defaults, defaultConfig: defaults)
        let ordered = SpotsModel(host: host, files: files, runs: SpotRuns(stopPause: 0.2))
        defer { ordered.quit() }

        await ordered.reload()
        XCTAssertEqual(ordered.entries.map(\.id), ["a", "d", "c", "b"])

        try ordered.files.config.write(SpotChoices(choices: [SpotChoices.Choice(id: "b"), SpotChoices.Choice(id: "a")]))
        await ordered.reload()
        XCTAssertEqual(ordered.entries.map(\.id), ["b", "d", "c", "a"])
    }

    func testTheDefaultConfigSizesASpotUnderThePersonsSize() async throws {
        try script("a", toml: "title = 'A'", "")
        try script("b", toml: "title = 'B'", "")
        try script("c", toml: "title = 'C'", "")
        let defaults = folder.appendingPathComponent("defaults.toml")
        try "[[spots]]\nid = \"a\"\nsize = \"small\"\n\n[[spots]]\nid = \"b\"\nsize = \"small\"\n".write(to: defaults, atomically: true, encoding: .utf8)
        let files = AppPlaces(environment: model.files.environment, home: folder, defaults: self.defaults, defaultConfig: defaults)
        let sized = SpotsModel(host: host, files: files, runs: SpotRuns(stopPause: 0.2))
        defer { sized.quit() }
        try sized.files.config.write(SpotChoices(choices: [SpotChoices.Choice(id: "b", size: .large)]))

        await sized.reload()

        XCTAssertEqual(Dictionary(uniqueKeysWithValues: sized.entries.map { ($0.id, $0.size) }), ["a": .small, "b": .large, "c": .wide])
    }

    func testADownloadedUpdateReadsEachSpotThatListsItWhileThePanelIsHidden() async throws {
        let seen = folder.appendingPathComponent("seen").path
        try script("news", toml: "[on]\n\"openspot.panel.open\" = true\n\"openspot.app.update\" = true", "\(TestSpot.event); [ \"$ev\" = openspot.app.update ] && printf '%s' \"$val\" > '\(seen)'; printf 'frame=\\ntitle=News\n'")
        try script("other", toml: "[on]\n\"openspot.panel.open\" = true\n\"openspot.app.front\" = true", "printf 'frame=\\ntitle=Other\n'")
        try await model.reloadOnPanel()

        model.updateIsReady("0.3.0")

        try await wait("the read of the update") { (try? String(contentsOfFile: seen, encoding: .utf8)) == "0.3.0" }
    }

    func testAPointOfThePanelFindsTheCardWhosePlaceHoldsIt() async throws {
        try script("one", toml: "title = 'One'", "")
        try script("two", toml: "title = 'Two'", "")
        try await model.reloadOnPanel()
        let first = try XCTUnwrap(model.placements.first)
        let second = try XCTUnwrap(model.placements.dropFirst().first)
        let gap = CGPoint(x: first.rect.maxX + SpotTokens.columnGap / 2, y: first.rect.midY)

        XCTAssertEqual(model.card(at: CGPoint(x: first.rect.midX, y: first.rect.midY)), model.visible[first.index].id)
        XCTAssertEqual(model.card(at: CGPoint(x: second.rect.midX, y: second.rect.midY)), model.visible[second.index].id)
        XCTAssertNil(model.card(at: gap))
        XCTAssertNil(model.card(at: CGPoint(x: -1, y: -1)))
    }

    func testATypedSearchShowsEachResultAsAFullWidthRowAndAnEmptyOneKeepsThePanel() async throws {
        try script("one", toml: "title = 'One'", "")
        try script("two", toml: "title = 'Two'", "")
        try await model.reloadOnPanel()
        let panel = model.placements

        model.search("o")
        XCTAssertEqual(model.placements.map(\.size), [.strip, .strip])
        XCTAssertEqual(model.placements.map(\.row), [0, 1])

        model.search("")
        XCTAssertEqual(model.placements, panel)
    }

    func testAWatchedChangeFindsAScriptMadeExecutableSinceTheLastLoad() async throws {
        let late = spots.spotFile("late")
        try FileManager.default.createDirectory(at: late.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "#!/bin/sh\necho late\n".write(to: late, atomically: false, encoding: .utf8)
        try await model.reloadOnPanel()
        XCTAssertFalse(model.entries.contains { $0.id == "late" })

        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: late.path)
        await model.spotsChanged()

        XCTAssertTrue(model.entries.contains { $0.id == "late" })
    }

    func testAKeyAndItsHintLeaveTheSpotsFolderAsItIs() async throws {
        try script("one", toml: "title = 'One'", "")
        try script("two", toml: "title = 'Two'", "")
        try await model.reloadOnPanel()
        model.isShown = true
        let loose = spots.appendingPathComponent("loose", isDirectory: true)
        try FileManager.default.createDirectory(at: loose, withIntermediateDirectories: true)
        try "#!/bin/sh\n".writeScript(to: loose.appendingPathComponent("loose.sh"))

        model.selected = 1
        _ = model.handleKey(ActionKey(name: "x"))
        _ = model.hint

        XCTAssertTrue(FileManager.default.fileExists(atPath: loose.path))
    }

    func testABuildOfTheSameCardsFindsNothingAgain() async throws {
        try script("one", toml: "title = 'One'", "")
        try await model.reloadOnPanel()
        let updates = model.visibleUpdates

        model.rebuildEntries()

        XCTAssertEqual(model.visibleUpdates, updates)
    }

    func testAReadOfTheWarmUpRunsToItsEndAfterThePanelHides() async throws {
        let gate = folder.appendingPathComponent("gate").path
        try script("slow", toml: "[on]\n\"openspot.panel.open\" = true", "while [ ! -e '\(gate)' ]; do sleep 0.01; done\nprintf 'frame=\\ntitle=Read\\n'")
        try await model.reloadOnPanel()
        model.isWarming = true
        model.panelWillShow()
        model.isWarming = false
        model.panelWillHide()
        model.panelDidHide()

        FileManager.default.createFile(atPath: gate, contents: nil)

        try await wait("the read of the warm-up") { self.model.sheets["slow"]?.state.title == "Read" }
    }

    func testAnOpenWithNoChangeTellsNoReaderOfTheCards() async throws {
        try script("one", toml: "title = 'One'", "")
        try await model.reloadOnPanel()
        model.panelWillShow()
        model.panelWillHide()
        nonisolated(unsafe) var changed = false
        withObservationTracking { _ = model.entries } onChange: { changed = true }
        withObservationTracking { _ = model.sheets["one"]?.spot } onChange: { changed = true }

        model.panelWillShow()

        XCTAssertFalse(changed)
    }

    func testAShowReadsNoConfigAndChecksNoFolder() async throws {
        try script("one", toml: "title = 'One'", "")
        try script("two", toml: "title = 'Two'", "")
        try await model.reloadOnPanel()
        var arrangement = SpotChoices()
        arrangement.set(isOnPanel: true, of: "one")
        arrangement.set(isOnPanel: false, of: "two")
        try model.files.config.write(arrangement)
        try script("three", toml: "title = 'Three'", "")

        model.panelWillShow()

        XCTAssertEqual(Set(model.visible.map(\.id)), ["one", "two"])
    }

    func testAWatchedChangeOfTheConfigFileTakesIt() async throws {
        try script("one", toml: "title = 'One'", "")
        try script("two", toml: "title = 'Two'", "")
        try await model.reloadOnPanel()
        var arrangement = SpotChoices()
        arrangement.set(isOnPanel: true, of: "one")
        arrangement.set(isOnPanel: false, of: "two")

        try model.files.config.write(arrangement)
        await model.spotsChanged()

        XCTAssertEqual(model.visible.map(\.id), ["one"])
    }

    func testAnOpenPanelReadsAgainAScriptWhoseBodyAloneChanged() async throws {
        try script("cups", toml: "[on]\n\"openspot.panel.open\" = true", "printf 'frame=\\ntitle=One cup\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        try await wait("the first read") { model.entries.first { $0.id == "cups" }?.state.title == "One cup" }

        try "#!/bin/sh\nprintf 'frame=\\ntitle=Two cups\\n'\n".write(to: spots.spotFile("cups"), atomically: false, encoding: .utf8)
        await model.spotsChanged()

        try await wait("the read of the changed body") { model.entries.first { $0.id == "cups" }?.state.title == "Two cups" }
    }

    func testAPressOfAListOpensItsSheetAndAStepBackClosesIt() async throws {
        try await openList()

        XCTAssertEqual(host.shows, 1)
        XCTAssertTrue(model.stepBack())

        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(model.sheets["list"]?.isOpen, false)
    }

    func testPointingAtARowSelectsItUnlessItsMenuIsOpen() async throws {
        try script("list", toml: "", "printf 'button=copy\\ntitle=Copy\\nshortcut=cmd+c\\n\\nbutton=mark\\ntitle=Mark\\n\\nitem=a\\ntitle=Apple\\n\\nitem=b\\ntitle=Banana\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openItems?.shown.count == 2 }
        let rows = try XCTUnwrap(model.openItems?.shown)

        model.point(at: .item(rows[1]))
        XCTAssertEqual(model.openItems?.selectedItem?.run, rows[1].run)

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        model.point(at: .item(rows[0]))
        XCTAssertEqual(model.openItems?.selectedItem?.run, rows[1].run)
    }

    func testTheSearchOfAnOpenListFiltersItsRowsAndLeavesThePanelsSearch() async throws {
        try await openList()

        model.search("ban")

        try await wait("the found rows") { model.openItems?.shown.map(\.run) == ["b"] }
        XCTAssertEqual(model.query, "")
    }

    func testReturnRightAfterAKeyRunsTheFirstRowOfTheNewText() async throws {
        let picks = folder.appendingPathComponent("picks").path
        try script("list", toml: "", """
        case "$1" in
          show) printf 'item=a\\ntitle=Apple\\n\\nitem=b\\ntitle=Banana\\n' ;;
          *) echo "$1 $(sed -n 's/^input\\.openspot\\.item=//p')" >> '\(picks)' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openItems?.shown.count == 2 }

        model.search("ban")
        model.runSelectedItem()

        try await wait("the pick") { FileManager.default.fileExists(atPath: picks) }
        XCTAssertEqual(try String(contentsOfFile: picks, encoding: .utf8), "press b\n")
    }

    func testAnArrowRightAfterAKeyMovesInTheRowsOfTheNewText() async throws {
        try script("list", toml: "", "printf 'item=a\\ntitle=Apple\\n\\nitem=b\\ntitle=Banana\\n\\nitem=c\\ntitle=Blueberry\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openItems?.shown.count == 3 }

        model.search("bl")
        model.moveItem(by: 1)

        XCTAssertEqual(model.openItems?.shown.map(\.run), ["c"])
        XCTAssertEqual(model.openItems?.selectedItem?.run, "c")
    }

    func testAKeyInAnOpenListShowsItsRowsBeforeTheSetterReturns() async throws {
        try await openList()

        model.search("ban")

        XCTAssertEqual(model.openItems?.shown.map(\.run), ["b"])
        XCTAssertEqual(model.openItems?.isFinding, false)
    }

    func testAPressOfAnItemWithAFormAsksForItsValuesAndRunsTheItemWithThem() async throws {
        let given = folder.appendingPathComponent("given").path
        try script("list", toml: "", """
        input=$(cat)
        case "$1 $(printf '%s\\n' "$input" | sed -n 's/^input\\.openspot\\.item=//p')" in
          'press custom')
            case $input in
              *input.minutes=*) printf '%s\\n' "$input" | sed -n 's/^input.minutes=//p' > '\(given)' ;;
              *) printf 'frame=\\ntype=form\\ntitle=Minutes\\n\\nfield=minutes\\ntitle=Minutes\\n' ;;
            esac
            ;;
          *) printf 'item=a\\ntitle=Apple\\n\\nitem=custom\\ntitle=Custom…\\nclose=false\\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openItems?.shown.count == 2 }
        let item = try XCTUnwrap(model.openItems?.shown.first { $0.run == "custom" })

        model.runItem(item)

        try await wait("the form") { model.form?.action.id == "press" }
        XCTAssertTrue(model.isShown)
        model.setFormValue("45", for: "minutes")
        model.submitForm()
        try await wait("the minutes") { (try? String(contentsOfFile: given, encoding: .utf8)) == "45\n" }
    }

    func testReturnOnASearchThatFindsNothingOpensTheFormOfTheActionThatTakesTextWithTheWordsInIt() async throws {
        let given = folder.appendingPathComponent("given").path
        try script("list", toml: "[actions.start]\ninputs.minutes = { type = 'text', required = true }\n[on]\n\"openspot.sheet.open\" = true", """
        case "$1" in
          start) sed -n 's/^input.minutes=//p' > '\(given)' ;;
          *) printf 'button=start\\ntitle=Keep awake for…\\nscope=spot\\nclose=false\\n\\nitem=a\\ntitle=Apple\\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openItems?.shown.count == 1 }

        model.search("45")
        try await wait("the row that makes the action") { model.createAction?.title == "Keep awake for…" }
        model.runSelectedItem()

        try await wait("the form") { model.form?.action.id == "start" }
        XCTAssertEqual(model.form?.draft.values["minutes"], "45")
        model.submitForm()
        try await wait("the minutes") { (try? String(contentsOfFile: given, encoding: .utf8)) == "45\n" }
    }

    func testReturnOnASearchThatFindsNothingCallsAnActionWhoseTextIsOptionalWithTheWordsAndOpensTheFormItAnswers() async throws {
        let given = folder.appendingPathComponent("given").path
        try script("list", toml: "[actions.new]\ninputs.url = 'text'\ninputs.title = 'text'\n[on]\n\"openspot.sheet.open\" = true", """
        input=$(cat)
        case "$1" in
          new)
            case $input in
              *input.title=*) printf '%s\\n' "$input" > '\(given)' ;;
              *) printf 'frame=\\ntype=form\\ntitle=New link\\n\\nfield=title\\ntitle=Name\\n\\nfield=url\\ntitle=Link\\nvalue=%s\\n' "$(printf '%s\\n' "$input" | sed -n 's/^input.url=//p')" ;;
            esac
            ;;
          *) printf 'button=new\\ntitle=New link\\nscope=spot\\nclose=false\\n\\nitem=a\\ntitle=Apple\\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openItems?.shown.count == 1 }

        model.search("example.com")
        try await wait("the row that makes the action") { model.createAction?.title == "New link" }
        model.runSelectedItem()

        try await wait("the form of the spot") { model.form?.draft.form.title == "New link" }
        XCTAssertEqual(model.form?.draft.form.fields.map(\.label), ["Name", "Link"])
        XCTAssertEqual(model.form?.draft.values["url"], "example.com")
        model.setFormValue("Example", for: "title")
        model.submitForm()
        try await wait("the new link") { ((try? String(contentsOfFile: given, encoding: .utf8)) ?? "").contains("input.title=Example") }
    }

    func testAnEmptySearchStartsTheListWithTheNewActionSelectedAndReturnOpensItsForm() async throws {
        try script("list", toml: "[actions.new]\ninputs.url = 'text'\n[on]\n\"openspot.sheet.open\" = true", """
        case "$1" in
          new) printf 'frame=\\ntype=form\\ntitle=New link\\n\\nfield=url\\ntitle=Link\\n' ;;
          *) printf 'button=new\\ntitle=New link\\nscope=spot\\nshortcut=cmd+n\\nclose=false\\n\\nitem=a\\ntitle=Apple\\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openItems?.shown.count == 2 }

        XCTAssertEqual(model.openItems?.shown.map(\.title), ["New link", "Apple"])
        XCTAssertEqual(model.openItems?.shown.first?.shortcut, "cmd+n")
        XCTAssertEqual(model.openItems?.selectedItem?.title, "New link")
        XCTAssertNil(model.target?.item)

        model.search("app")
        try await wait("the search") { model.openItems?.shown.map(\.title) == ["Apple"] }
        model.search("")
        try await wait("the empty search") { model.openItems?.shown.map(\.title) == ["New link", "Apple"] }

        model.moveItem(by: 1)
        XCTAssertEqual(model.openItems?.selectedItem?.title, "Apple")
        model.moveItem(by: -1)
        model.runSelectedItem()

        try await wait("the form of the new action") { model.form?.draft.form.title == "New link" && model.form?.action.id == "new" }
    }

    func testReturnOnASearchThatFindsNothingTakesTheNewActionBeforeAnotherThatTakesText() async throws {
        try script("list", toml: "[actions.rename]\ninputs.name = 'text'\n[actions.new]\ninputs.url = 'text'\n[on]\n\"openspot.sheet.open\" = true", """
        printf 'button=rename\\ntitle=Rename\\nscope=spot\\n\\nbutton=new\\ntitle=New link\\nscope=spot\\nshortcut=cmd+n\\n\\nitem=a\\ntitle=Apple\\n'
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openItems?.holdsItems == true }

        model.search("example.com")

        try await wait("the row that makes the action") { model.createAction != nil }
        XCTAssertEqual(model.createAction?.title, "New link")
    }

    func testAPressOfAnItemThatAnswersWithAFormAsksForItsValuesAndPressesTheItemWithThem() async throws {
        let given = folder.appendingPathComponent("given").path
        try script("list", toml: "[on]\n\"openspot.sheet.open\" = true", """
        input=$(cat)
        case "$1" in
          press)
            case $input in
              *input.minutes=*) printf '%s\\n' "$input" | sed -n 's/^input.minutes=//p' > '\(given)' ;;
              *) printf 'frame=\\ntype=form\\ntitle=Minutes\\n\\nfield=minutes\\ntitle=Minutes\\n' ;;
            esac
            ;;
          *) printf 'item=a\\ntitle=Apple\\n\\nitem=custom\\ntitle=Custom…\\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openItems?.shown.count == 2 }
        let item = try XCTUnwrap(model.openItems?.shown.first { $0.run == "custom" })

        model.runItem(item)

        try await wait("the form") { model.form != nil }
        XCTAssertTrue(model.isShown)
        model.setFormValue("45", for: "minutes")
        model.submitForm()
        try await wait("the minutes") { (try? String(contentsOfFile: given, encoding: .utf8)) == "45\n" }
    }

    func testAButtonOfAnItemThatAnswersWithAFormAsksForItsValuesAndCallsItsActionWithThemAndTheItem() async throws {
        let given = folder.appendingPathComponent("given").path
        try script("list", toml: "[on]\n\"openspot.sheet.open\" = true", """
        input=$(cat)
        case "$1" in
          rename)
            case $input in
              *input.name=*) printf '%s\\n' "$input" | sed -nE 's/^input[.](openspot[.]item|name)=//p' | tr '\\n' ' ' > '\(given)' ;;
              *) printf 'frame=\\ntype=form\\ntitle=Rename\\n\\nfield=name\\ntitle=Name\\n' ;;
            esac
            ;;
          *) printf 'button=rename\\ntitle=Rename\\nclose=false\\n\\nitem=a\\ntitle=Apple\\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openItems?.shown.count == 1 }
        let item = try XCTUnwrap(model.openItems?.shown.first)
        let rename = try XCTUnwrap(model.openEntry?.spot.frameActions.first { $0.id == "rename" })

        model.run(rename, on: SpotsModel.Target(entry: try XCTUnwrap(model.openEntry), item: item))

        try await wait("the form") { model.form?.action.id == "rename" }
        model.setFormValue("Pear", for: "name")
        model.submitForm()
        try await wait("the name and the item") { (try? String(contentsOfFile: given, encoding: .utf8)) == "Pear a " }
    }

    func testAButtonThatClosesButAnswersWithAFormKeepsThePanelAndAsks() async throws {
        try script("list", toml: "[on]\n\"openspot.sheet.open\" = true", """
        case "$1" in
          editor) printf 'frame=\\ntype=form\\ntitle=Editor\\n\\nfield=name\\ntitle=Name\\n' ;;
          *) printf 'button=editor\\ntitle=Change editor\\nscope=spot\\n\\nitem=a\\ntitle=Apple\\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openItems?.shown.count == 1 }
        let editor = try XCTUnwrap(model.openEntry?.spot.frameActions.first { $0.id == "editor" })

        model.run(editor, on: SpotsModel.Target(entry: try XCTUnwrap(model.openEntry), item: nil))

        try await wait("the form") { model.form?.action.id == "editor" }
        XCTAssertEqual(host.dismissals, 0)
    }

    func testAButtonWhoseActionLacksARequiredInputOpensItsDrawnFormTitledByTheButton() async throws {
        try script("list", toml: "[actions.start]\ninputs.minutes = { type = 'text', required = true }\n[on]\n\"openspot.sheet.open\" = true", """
        printf 'button=start\\ntitle=Keep awake for…\\nscope=spot\\n\\nitem=a\\ntitle=Apple\\n'
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openItems?.shown.count == 1 }
        let start = try XCTUnwrap(model.openEntry?.spot.frameActions.first { $0.id == "start" })

        model.run(start, on: SpotsModel.Target(entry: try XCTUnwrap(model.openEntry), item: nil))

        try await wait("the form") { model.form?.action.id == "start" }
        XCTAssertEqual(model.form?.draft.form.title, "Keep awake for…")
    }

    func testAListDrawsAheadOnlyThePicturesOfTheRowsOnItsFirstScreen() async throws {
        try script("apps", toml: "", "for i in $(seq 1 100); do printf 'item=a%s\\ntitle=App %s\\nicon=/Applications/A%s.app\\n\\n' $i $i $i; done")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("apps")
        try await wait("the rows and their pictures") { model.openItems?.shown.count == 100 && !host.prepared.isEmpty }

        let first = SpotTokens.firstScreen(perLine: 1)
        XCTAssertLessThan(first, 20)
        XCTAssertEqual(Set(host.prepared.map(\.run)), Set((1...first).map { "a\($0)" }))
    }

    func testAListDrawsAheadTheRowsItShowsFirstWithARecentPickOnTop() async throws {
        try script("apps", toml: "", "for i in $(seq 1 100); do printf 'item=a%s\\ntitle=App %s\\nicon=/Applications/A%s.app\\n\\n' $i $i $i; done")
        let host = FakeHost()
        let ranked = SpotsModel(host: host, files: model.files, runs: SpotRuns(stopPause: 0.2, recent: { _ in ["a50"] }, prepare: { await host.prepare($0, glyphs: $1) }))
        host.model = ranked
        defer { ranked.quit() }
        await ranked.reload()
        ranked.isShown = true
        ranked.panelWillShow()
        ranked.press("apps")
        try await wait("the rows and their pictures") { ranked.openItems?.shown.count == 100 && !host.prepared.isEmpty }

        XCTAssertEqual(ranked.openItems?.shown.first?.run, "a50")
        XCTAssertTrue(host.prepared.contains { $0.run == "a50" })
    }

    func testAListAsksForThePicturesOfAllItsGlyphsOnce() async throws {
        try script("faces", toml: "", "for i in $(seq 1 100); do printf 'item=f%s\\ntitle=Face %s\\nicon=😀\\n\\n' $i $i; done")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("faces")
        try await wait("the glyphs") { !host.glyphLists.isEmpty }

        XCTAssertEqual(host.glyphLists, [Array(repeating: "😀", count: 100)])
    }

    func testTheCardsAskForTheirGlyphsOnceWhenTheirSpotsLoad() async throws {
        try script("party", toml: "title = 'Party'\nicon = '🎉'", "")
        try script("plain", toml: "title = 'Plain'", "")
        try await model.reloadOnPanel()
        let first = model.entries
        try script("plain", toml: "title = 'Plain again'", "")
        try await model.reloadOnPanel()

        XCTAssertNotEqual(model.entries, first)
        XCTAssertEqual(host.cardGlyphs, [["🎉"]])
    }

    func testAReadOfTheSameRowsGivesTheGlyphsItCollectedBefore() async throws {
        let calls = folder.appendingPathComponent("calls").path
        try script("faces", toml: "", "echo x >> '\(calls)'; printf 'frame=\\ntitle=Read %s\\n\\n' $(wc -l < '\(calls)'); for i in $(seq 1 100); do printf 'item=f%s\\ntitle=Face %s\\nicon=😀\\n\\n' $i $i; done")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("faces")
        try await wait("the glyphs") { !host.glyphLists.isEmpty }
        let sheet = try XCTUnwrap(model.sheets["faces"])
        try await wait("the end of the first read") { sheet.calls.isEmpty }

        sheet.show(need: .change)
        try await wait("the second read") { (try? String(contentsOfFile: calls, encoding: .utf8))?.count == 4 }
        try await wait("the end of the second read") { sheet.calls.isEmpty }

        XCTAssertEqual(host.glyphLists.count, 2)
        XCTAssertTrue(host.glyphLists[0].withUnsafeBufferPointer { first in host.glyphLists[1].withUnsafeBufferPointer { $0.baseAddress == first.baseAddress } })
    }

    func testAStepBackClearsTheSearchBeforeItClosesTheList() async throws {
        try await openList()
        model.search("ban")

        XCTAssertTrue(model.stepBack())
        XCTAssertEqual(model.openSheetID, "list")
        XCTAssertEqual(model.searchText, "")
        XCTAssertTrue(model.stepBack())

        XCTAssertNil(model.openSheetID)
        XCTAssertFalse(model.stepBack())
    }

    private func openSilentList() async throws {
        try script("list", toml: "title = 'List'", "[ \"$1\" = show ] && printf 'item=a\\ntitle=A\\n'\nexit 0")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { self.model.transition.phase == .open && self.model.openItems?.shown.map(\.title) == ["A"] }
    }

    func testAPickClosesThePanelAndTheListRemembersTheRowOnceThePanelHasFaded() async throws {
        try await openSilentList()
        let entry = try XCTUnwrap(model.openEntry)

        model.pick(SpotItem(title: "Banana", run: "b"), of: entry)

        try await wait("the close after the call") { self.host.dismissals == 1 }
        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(model.files.recent(of: "list"), ["b"])
    }

    func testOpeningASheetClosesTheRunOfTheSheetBefore() async throws {
        try await openList()
        try script("other", toml: "", "printf 'item=a\\ntitle=A\\n'")
        try await model.reloadOnPanel()

        model.pushFirst("other", moving: true)

        try await wait("the other sheet") { model.openSheetID == "other" }
        XCTAssertEqual(model.runs.openID, "other")
        XCTAssertEqual(model.sheets["list"]?.isOpen, false)
    }

    func testTheCloseButtonMovesTheSheetAndAFadedPickCutsIt() async throws {
        try await openSilentList()

        host.motions = []
        model.closeSheet(moving: true)
        XCTAssertEqual(host.motions.compactMap { $0 }, [.grow(isOpen: false)])
        model.pushFirst("list", moving: true)
        try await wait("the open list") { model.openSheetID == "list" && model.transition.phase == .open && !self.host.motions.isEmpty }
        host.motions = []
        model.pick(SpotItem(title: "Apple", run: "a"), of: try XCTUnwrap(model.openEntry))

        try await wait("the close after the call") { self.model.openSheetID == nil }
        XCTAssertEqual(host.motions.compactMap { $0 }, [])
        XCTAssertFalse(host.motions.isEmpty)
    }

    func testAPanelThatHidesKeepsASheetOfPartsAndShowsItAgainWhenItOpens() async throws {
        try script("parts", toml: "", "printf 'frame=\\nclass=gap-part\\n\\nfield=a\\ntitle=A\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.pushFirst("parts", moving: true)
        try await wait("the open sheet") { model.openSheetID == "parts" && model.openParts != nil }

        model.panelWillHide()
        model.panelDidHide()
        XCTAssertEqual(model.openSheetID, "parts")
        XCTAssertNotNil(model.openParts)

        model.panelWillShow()
        XCTAssertEqual(model.openSheetID, "parts")
        XCTAssertNotNil(model.openParts)
    }

    func testAPanelThatEndsItsSessionCutsASheetOfPartsAndItsRun() async throws {
        try script("parts", toml: "", "printf 'frame=\\nclass=gap-part\\n\\ntext=a\\ntitle=A\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.pushFirst("parts", moving: true)
        try await wait("the open sheet") { model.openSheetID == "parts" && model.openParts != nil }

        host.motions = []
        model.endSession()

        XCTAssertNil(model.openSheetID)
        XCTAssertNil(model.runs.openID)
        XCTAssertEqual(host.motions.compactMap { $0 }, [])
        XCTAssertFalse(host.motions.isEmpty)
    }

    func testASizeInAReadLeavesTheCardAtItsDefaultSize() async throws {
        try script("grow", toml: "[on]\n\"openspot.panel.open\" = true", "printf 'frame=\\ndetail=Read\\nsize=large\\n'")
        try await model.reloadOnPanel()
        model.panelWillShow()
        try await wait("the read") { model.visible.first?.state.subtitle == "Read" }

        XCTAssertEqual(model.visible.first?.size, .wide)
    }

    func testASubmitThatEndsAfterThePersonOpenedANewFormLeavesTheNewForm() async throws {
        let gate = folder.appendingPathComponent("gate").path
        let reads = folder.appendingPathComponent("reads").path
        try script("list", toml: "", """
        case "$1" in
          new)
            input=$(cat)
            if [ -z "$input" ]; then printf 'frame=\\ntype=form\\ntitle=New\\n\\nfield=a\\ntitle=A\\n'; exit 0; fi
            touch '\(folder.appendingPathComponent("saving").path)'
            n=0; while [ ! -f '\(gate)' ] && [ $n -lt 1500 ]; do sleep 0.02; n=$((n + 1)); done
            printf 'b\\n' ;;
          edit) printf 'frame=\\ntype=form\\ntitle=Edit\\n\\nfield=e\\ntitle=E\\n' ;;
          *)
            echo read >> '\(reads)'
            printf 'button=new\\ntitle=New\\nscope=spot\\n\\nbutton=edit\\ntitle=Edit\\nscope=spot\\n\\nitem=a\\ntitle=Apple\\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openEntry?.spot.frameActions.contains { $0.scope == .spot } == true }
        let entry = try XCTUnwrap(model.openEntry)
        let action = try XCTUnwrap(entry.spot.frameActions.first { $0.id == "new" })
        let edit = try XCTUnwrap(entry.spot.frameActions.first { $0.id == "edit" })
        model.openForm(action, on: SpotsModel.Target(entry: entry, item: nil))
        try await wait("the form") { model.form != nil }
        model.setFormValue("x", for: "a")
        model.submitForm()
        try await wait("the save") { FileManager.default.fileExists(atPath: self.folder.appendingPathComponent("saving").path) }

        model.cancelForm()
        model.openForm(edit, on: SpotsModel.Target(entry: entry, item: nil))
        try await wait("the new form") { model.form?.action.id == "edit" }
        FileManager.default.createFile(atPath: gate, contents: Data())

        try await wait("the read after the save") {
            ((try? String(contentsOfFile: reads, encoding: .utf8)) ?? "").split(separator: "\n").count == 2 && model.openItems?.isLoading == false
        }
        XCTAssertEqual(model.form?.action.id, "edit")
    }

    func testThePanelsShowAndHideStepsSelectTheFirstCardAndLeaveEditSpots() async throws {
        try script("list", toml: "", "printf 'item=a\\ntitle=Apple\\n'")
        try script("other", toml: "", "printf 'item=a\\ntitle=A\\n'")
        try await model.reloadOnPanel()
        model.selected = 1
        model.arrange()

        model.panelWillHide()

        XCTAssertFalse(model.isArranging)
        XCTAssertFalse(model.isShown)
        model.panelWillShow()
        XCTAssertEqual(model.selected, 0)
        try await wait("the shown panel") { model.isShown }
    }

    func testTheSearchStaysThroughAHideUntilEsc() async throws {
        try await model.reloadOnPanel()
        model.panelWillShow()
        model.search("ban")

        model.panelWillHide()
        model.panelDidHide()
        model.panelWillShow()

        XCTAssertEqual(model.searchText, "ban")
        XCTAssertTrue(model.stepBack())
        XCTAssertEqual(model.searchText, "")
    }

    func testTheOpenAtLaunchWaitsAtMostTwoSecondsForTheReads() async throws {
        let gate = folder.appendingPathComponent("gate").path
        try script("stuck", toml: "[on]\n\"openspot.panel.open\" = true", "n=0; while [ ! -f '\(gate)' ] && [ $n -lt 1500 ]; do sleep 0.02; n=$((n + 1)); done")
        try await model.reloadOnPanel()
        model.panelWillShow()
        let start = ContinuousClock.now

        await model.waitForShows()

        let waited = ContinuousClock.now - start
        XCTAssertTrue(model.runs.isShowing)
        XCTAssertGreaterThanOrEqual(waited, .seconds(2))
        XCTAssertLessThan(waited, .seconds(20))
        FileManager.default.createFile(atPath: gate, contents: nil)
        try await wait("the end of the read") { !model.runs.isShowing }
    }

    func testAFirstLaunchOpensThePanelOnThePanelAndSaysNothingWhenItCloses() async {
        await model.beginFirstLaunch()

        XCTAssertEqual(host.presents, 1)
        XCTAssertNil(model.openSheetID)
        model.panelWillHide()
        model.panelDidHide()
        XCTAssertEqual(host.confirms, [])
        XCTAssertFalse(model.isFirstLaunch)
    }

    func testAFormOfSeveralPicksStaysOpenThroughEachPickReadsTheSpotAgainAndSelectsAllOnCommandShiftA() async throws {
        let sent = folder.appendingPathComponent("sent").path
        let reads = folder.appendingPathComponent("reads").path
        try script("list", toml: "", """
        case "$1" in
          pick)
            input=$(cat)
            [ -z "$input" ] || printf '%s\n' "$input" >> '\(sent)'
            printf 'frame=\\ntype=form\\ntitle=Pick\n\nchoice=shown\ntitle=Shown\ntype=multiple\nvalue=a\n\noption=a\ntitle=Apple\n\noption=b\ntitle=Banana\n\noption=c\ntitle=Cherry\n' ;;
          *)
            echo read >> '\(reads)'
            printf 'button=pick\ntitle=Pick\nscope=spot\n\nitem=a\ntitle=Apple\n' ;;
        esac
        """)
        let sends = { ((try? String(contentsOfFile: sent, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init) }
        let readCount = { ((try? String(contentsOfFile: reads, encoding: .utf8)) ?? "").split(separator: "\n").count }
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openEntry?.spot.frameActions.contains { $0.scope == .spot } == true }
        let entry = try XCTUnwrap(model.openEntry)
        let action = try XCTUnwrap(entry.spot.frameActions.first { $0.id == "pick" })
        model.openForm(action, on: SpotsModel.Target(entry: entry, item: nil))
        try await wait("the form") { model.form != nil }
        XCTAssertEqual(model.form?.draft.choices?.shown.map(\.isOn), [true, false, false])
        let before = readCount()

        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        try await wait("the pick") { sends() == ["input.shown=b"] }
        try await wait("the read after the pick") { readCount() > before }
        XCTAssertNotNil(model.form)
        XCTAssertEqual(model.form?.draft.choices?.selectedItem?.run, "b")
        XCTAssertTrue(model.handleKey(ActionKey(name: "a", isCommand: true, isShift: true)))
        try await wait("select all") { sends().count == 2 }

        XCTAssertEqual(sends().last, "input.shown=b\\nc")
        XCTAssertNotNil(model.form)
    }

    func testAFormOfOneChoiceSearchesItsRowsWithTheFieldAndEscapeClearsTheSearchFirst() async throws {
        let sent = folder.appendingPathComponent("sent").path
        try script("list", toml: "", """
        case "$1" in
          pick)
            input=$(cat)
            [ -z "$input" ] || printf '%s\n' "$input" >> '\(sent)'
            printf 'frame=\\ntype=form\\ntitle=Pick\n\nchoice=shown\ntitle=Shown\ntype=multiple\nvalue=a\n\noption=a\ntitle=Apple\n\noption=b\ntitle=Banana\n\noption=c\ntitle=Blueberry\n' ;;
          *) printf 'button=pick\ntitle=Pick\nscope=spot\n\nitem=a\ntitle=Apple\n' ;;
        esac
        """)
        let sends = { ((try? String(contentsOfFile: sent, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init) }
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openEntry?.spot.frameActions.contains { $0.scope == .spot } == true }
        let entry = try XCTUnwrap(model.openEntry)
        model.openForm(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "pick" }), on: SpotsModel.Target(entry: entry, item: nil))
        try await wait("the form") { model.form != nil }

        XCTAssertTrue(model.showsSearch)
        model.search("b")
        XCTAssertEqual(model.searchText, "b")
        XCTAssertEqual(model.form?.draft.choices?.shown.map(\.title), ["Banana", "Blueberry"])
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        try await wait("the pick") { sends() == ["input.shown=c"] }
        try await wait("the form again") { model.form?.draft.choices?.shown.first?.isOn == false && model.form?.draft.choices?.query == "b" }
        XCTAssertEqual(model.form?.draft.choices?.selectedItem?.run, "c")
        XCTAssertEqual(model.openItems?.query, "")
        XCTAssertTrue(model.handleKey(ActionKey(name: "escape")))
        XCTAssertEqual(model.searchText, "")
        XCTAssertNotNil(model.form)
        XCTAssertEqual(model.form?.draft.choices?.shown.count, 3)
        XCTAssertTrue(model.handleKey(ActionKey(name: "escape")))
        XCTAssertNil(model.form)
    }

    func testReturnSavesAFormOfOneFieldAndCommandReturnSavesOneThatWritesLines() async throws {
        let sent = folder.appendingPathComponent("sent").path
        try script("list", toml: "", """
        case "$1" in
          add|note)
            input=$(cat)
            if [ -n "$input" ]; then printf '%s %s\n' "$1" "$(printf '%s' "$input" | tr '\n' ' ')" >> '\(sent)'; exit 0; fi
            if [ "$1" = add ]; then
              printf 'frame=\\ntype=form\\ntitle=Add\n\nfield=name\ntitle=Name\n'
            else
              printf 'frame=\\ntype=form\\ntitle=Note\n\nfield=text\ntitle=Text\ntype=multiline\n'
            fi ;;
          *) printf 'button=add\ntitle=Add\nscope=spot\n\nbutton=note\ntitle=Note\nscope=spot\n\nitem=a\ntitle=Apple\n' ;;
        esac
        """)
        let sends = { ((try? String(contentsOfFile: sent, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init) }
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openEntry?.spot.frameActions.contains { $0.scope == .spot } == true }
        let entry = try XCTUnwrap(model.openEntry)

        model.openForm(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "add" }), on: SpotsModel.Target(entry: entry, item: nil))
        try await wait("the form of one field") { model.form?.draft.form.fields.count == 1 }
        XCTAssertTrue(KeyRow.hint(of: model.formRows).hasPrefix("⏎ Save"), KeyRow.hint(of: model.formRows))
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        try await wait("the save on Return") { sends().count == 1 }
        XCTAssertTrue(sends()[0].hasPrefix("add "), sends()[0])
        try await wait("the form closed") { model.form == nil }

        model.openForm(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "note" }), on: SpotsModel.Target(entry: entry, item: nil))
        try await wait("the form of lines") { model.form?.draft.form.fields.first?.type == .multiline }
        XCTAssertTrue(KeyRow.hint(of: model.formRows).hasPrefix("⌘⏎ Save"), KeyRow.hint(of: model.formRows))
        XCTAssertFalse(model.handleKey(ActionKey(name: "return")))
        XCTAssertTrue(model.handleKey(ActionKey(name: "return", isCommand: true)))
        try await wait("the save on Command-Return") { sends().count == 2 }
        XCTAssertTrue(sends()[1].hasPrefix("note "), sends()[1])
    }

    func testTheArrowsWalkEachPartOfAFormWithSaveLastAndTurnAChoice() async throws {
        try script("list", toml: "", """
        case "$1" in
          add) printf 'frame=\\ntype=form\\ntitle=Add\n\nfield=link\ntitle=Link\n\nchoice=kind\ntitle=Kind\nvalue=a\n\noption=a\ntitle=A\n\noption=b\ntitle=B\n\nfield=name\ntitle=Name\n\nfield=note\ntitle=Note\ntype=multiline\n\nswitch=gift\ntitle=Gift\nvalue=false\n' ;;
          *) printf 'button=add\ntitle=Add\nscope=spot\n\nitem=a\ntitle=Apple\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openEntry?.spot.frameActions.contains { $0.scope == .spot } == true }
        let entry = try XCTUnwrap(model.openEntry)
        model.openForm(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "add" }), on: SpotsModel.Target(entry: entry, item: nil))
        try await wait("the form") { model.form != nil }

        XCTAssertEqual(model.form?.draft.focus.at, .field("link"))
        XCTAssertFalse(model.handleKey(ActionKey(name: "right")))
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertEqual(model.form?.draft.focus.at, .field("kind"))
        XCTAssertTrue(model.handleKey(ActionKey(name: "right")))
        XCTAssertEqual(model.form?.draft.values["kind"], "b")
        XCTAssertTrue(model.handleKey(ActionKey(name: "right")))
        XCTAssertEqual(model.form?.draft.values["kind"], "b")
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertEqual(model.form?.draft.focus.at, .field("name"))
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertEqual(model.form?.draft.focus.at, .field("note"))
        XCTAssertFalse(model.handleKey(ActionKey(name: "down")))
        model.focusFormField("name")
        XCTAssertTrue(model.handleKey(ActionKey(name: "down", isCommand: true)))
        XCTAssertEqual(model.form?.draft.focus.at, .save)
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertEqual(model.form?.draft.focus.at, .save)
        XCTAssertTrue(model.handleKey(ActionKey(name: "up")))
        XCTAssertEqual(model.form?.draft.focus.at, .field("gift"))
        XCTAssertTrue(model.handleKey(ActionKey(name: "right")))
        XCTAssertEqual(model.form?.draft.values["gift"], "true")
        XCTAssertTrue(model.handleKey(ActionKey(name: "up", isCommand: true)))
        XCTAssertEqual(model.form?.draft.focus.at, .field("link"))
    }

    func testReturnDoesTheActOfTheFocusedPartOfAForm() async throws {
        let sent = folder.appendingPathComponent("sent").path
        try script("list", toml: "", """
        case "$1" in
          add)
            input=$(cat)
            [ -z "$input" ] || { printf '%s %s\n' "$1" "$input" | tr '\n' ' ' >> '\(sent)'; printf '\n' >> '\(sent)'; }
            printf 'frame=\\ntype=form\\ntitle=Add\n\nfield=link\ntitle=Link\n\nfield=name\ntitle=Name\n\nchoice=kind\ntitle=Kind\nvalue=a\n\noption=a\ntitle=A\n\noption=b\ntitle=B\n' ;;
          *) printf 'button=add\ntitle=Add\nscope=spot\nclose=false\n\nitem=a\ntitle=Apple\n' ;;
        esac
        """)
        let sends = { ((try? String(contentsOfFile: sent, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init) }
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openEntry?.spot.frameActions.contains { $0.scope == .spot } == true }
        let entry = try XCTUnwrap(model.openEntry)
        model.openForm(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "add" }), on: SpotsModel.Target(entry: entry, item: nil))
        try await wait("the form") { model.form != nil }

        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        XCTAssertEqual(model.form?.draft.focus.at, .field("name"))
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        XCTAssertEqual(model.form?.draft.focus.at, .field("kind"))
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        XCTAssertEqual(model.form?.draft.picking, "kind")
        XCTAssertEqual(model.form?.draft.choices?.shown.map(\.title), ["A", "B"])
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertEqual(model.form?.draft.values["kind"], "a")
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        XCTAssertNil(model.form?.draft.picking)
        XCTAssertEqual(model.form?.draft.values["kind"], "b")
        XCTAssertEqual(model.form?.draft.focus.at, .field("kind"))
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        XCTAssertTrue(model.handleKey(ActionKey(name: "escape")))
        XCTAssertNil(model.form?.draft.picking)
        XCTAssertNotNil(model.form)
        XCTAssertTrue(sends().isEmpty)

        XCTAssertTrue(model.handleKey(ActionKey(name: "down", isCommand: true)))
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        try await wait("the sent form") { sends().count == 1 }
        XCTAssertTrue(sends()[0].contains("input.kind=b"))
    }

    func testAFormThatSendsItselfSaysItsWaitAndGivesWayToItsAnswer() async throws {
        let gate = folder.appendingPathComponent("gate").path
        try script("list", toml: "", """
        case "$1" in
          show) printf 'frame=\\ntype=form\\ntitle=Add\\nsend=true\\nwait=Reading the page\n\nfield=link\ntitle=Link\nvalue=https://a.example\n' ;;
          press)
            while [ ! -e '\(gate)' ]; do sleep 0.05; done
            printf 'frame=\\ntype=form\\ntitle=New\n\nfield=name\ntitle=Name\nvalue=Lamp\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")

        try await wait("the form that sends itself") { model.formSaving != nil }
        XCTAssertEqual(model.formSaving, "Reading the page…")
        XCTAssertEqual(model.form?.draft.values["link"], "https://a.example")
        FileManager.default.createFile(atPath: gate, contents: nil)
        try await wait("the form of the answer") { model.form?.draft.values["name"] == "Lamp" && model.formSaving == nil }
    }

    func testSaveSaysThatItSavesAtOnceAndTakesNoSecondPress() async throws {
        let gate = folder.appendingPathComponent("gate").path
        let sent = folder.appendingPathComponent("sent").path
        try script("list", toml: "", """
        case "$1" in
          add)
            input=$(cat)
            [ -z "$input" ] || { echo sent >> '\(sent)'; while [ ! -e '\(gate)' ]; do sleep 0.05; done; exit 0; }
            printf 'frame=\\ntype=form\\ntitle=Add\n\nfield=name\ntitle=Name\nvalue=Fern\n' ;;
          *) printf 'button=add\ntitle=Add\nscope=spot\nwait=Keeping the wish\n\nitem=a\ntitle=Apple\n' ;;
        esac
        """)
        let sends = { ((try? String(contentsOfFile: sent, encoding: .utf8)) ?? "").split(separator: "\n").count }
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openEntry?.spot.frameActions.contains { $0.scope == .spot } == true }
        let entry = try XCTUnwrap(model.openEntry)
        model.openForm(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "add" }), on: SpotsModel.Target(entry: entry, item: nil))
        try await wait("the form") { model.form != nil && model.waitLine.shown == nil }

        model.submitForm()
        XCTAssertEqual(model.formSaving, "Keeping the wish…")
        try await wait("the sent form") { sends() == 1 }
        XCTAssertNil(model.waitLine.shown)
        model.submitForm()
        FileManager.default.createFile(atPath: gate, contents: nil)
        try await wait("the end of the save") { model.formSaving == nil }

        XCTAssertEqual(sends(), 1)
    }

    func testTheFootSaysThatAFormWaitsForItsSpot() async throws {
        let gate = folder.appendingPathComponent("gate").path
        try script("list", toml: "", """
        case "$1" in
          add)
            while [ ! -e '\(gate)' ]; do sleep 0.05; done
            printf 'frame=\\ntype=form\\ntitle=Add\n\nfield=name\ntitle=Name\n' ;;
          read) while [ ! -e '\(gate).read' ]; do sleep 0.05; done
            printf 'frame=\\ntype=form\\ntitle=Read\n\nfield=link\ntitle=Link\n' ;;
          *) printf 'button=add\ntitle=Add\nscope=spot\n\nbutton=read\ntitle=Read\nscope=spot\nwait=Reading the page\n\nitem=a\ntitle=Apple\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openEntry?.spot.frameActions.contains { $0.scope == .spot } == true }
        let entry = try XCTUnwrap(model.openEntry)
        model.run(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "read" }), on: SpotsModel.Target(entry: entry, item: nil))
        try await wait("the words of the spot") { model.waitLine.shown != nil }
        XCTAssertEqual(model.waitLine.shown, WaitLine.Wait(words: "Reading the page…", run: nil))
        FileManager.default.createFile(atPath: gate + ".read", contents: nil)
        try await wait("the read form") { model.form != nil && model.waitLine.shown == nil }
        model.cancelForm()

        model.run(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "add" }), on: SpotsModel.Target(entry: entry, item: nil))
        try await wait("the waiting words") { model.waitLine.shown != nil }
        XCTAssertEqual(model.waitLine.shown, WaitLine.Wait(words: "Loading…", run: nil))
        FileManager.default.createFile(atPath: gate, contents: nil)
        try await wait("the form") { model.form != nil }
        XCTAssertNil(model.waitLine.shown)
    }

    func testThePressedRowSaysItsWait() async throws {
        let gate = folder.appendingPathComponent("gate").path
        try script("list", toml: "", """
        case "$1" in
          press)
            while [ ! -e '\(gate)' ]; do sleep 0.05; done
            printf 'frame=\\ntype=form\\ntitle=New\n\nfield=link\ntitle=Link\n' ;;
          *) printf 'items=items\n\nitem=add\nparent=items\ntitle=Add\nclose=false\nwait=Reading the page\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openItems?.shown.contains { $0.run == "add" } == true }
        model.runItem(try XCTUnwrap(model.openItems?.shown.first { $0.run == "add" }))
        try await wait("the words of the row") { model.waitLine.shown != nil }
        XCTAssertEqual(model.waitLine.shown, WaitLine.Wait(words: "Reading the page…", run: "add"))
        FileManager.default.createFile(atPath: gate, contents: nil)
        try await wait("the form") { model.form != nil && model.waitLine.shown == nil }
    }

    func testTheFormOfASettingMovesWithTheArrowsAndSearchesItsRows() async throws {
        try script("list", toml: "[settings]\npick = { type = 'text' }", """
        case "$1" in
          openspot.setting.change) printf 'frame=\\ntype=form\\ntitle=Pick\n\nchoice=shown\ntitle=Shown\ntype=multiple\nvalue=a\n\noption=a\ntitle=Apple\n\noption=b\ntitle=Banana\n\noption=c\ntitle=Cherry\n' ;;
          *) printf 'item=a\ntitle=Apple\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        XCTAssertFalse(model.changeSetting("pick", of: "gone"))
        XCTAssertTrue(model.changeSetting("pick", of: "list"))
        try await wait("the form") { model.form != nil }
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))

        XCTAssertEqual(model.form?.draft.choices?.selectedItem?.run, "c")
        XCTAssertTrue(model.showsSearch)
        model.search("ban")
        XCTAssertEqual(model.form?.draft.choices?.shown.map(\.run), ["b"])
    }

    func testAFormTakesThePlaceOfThePartsOfTheSheetItOpensOn() async throws {
        try script("agenda", toml: "[settings]\npick = { type = 'text' }", """
        case "$1" in
          openspot.setting.change) printf 'frame=\\ntype=form\\ntitle=Pick\n\nchoice=shown\ntitle=Shown\ntype=multiple\nvalue=a\n\noption=a\ntitle=Apple\n\noption=b\ntitle=Banana\n' ;;
          *) printf 'frame=\\nclass=gap-part\n\nnumber=next\nvalue=09:30\nclass=wide:flex square:flex strip:flex large:flex\n\nitems=items\nclass=card:hidden\n\nitem=e\nparent=items\ntitle=Standup\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("agenda")
        try await wait("the sheet of parts") { model.shownParts(of: "agenda")?.showsRows == true }
        XCTAssertTrue(model.changeSetting("pick", of: "agenda"))
        try await wait("the form") { model.form != nil }

        XCTAssertNil(model.shownParts(of: "agenda"))
        XCTAssertNil(model.openParts)
        model.cancelForm()
        XCTAssertNotNil(model.shownParts(of: "agenda"))
    }

    func testAFormThatArrivesAfterThePanelHidDoesNotOpen() async throws {
        let gate = folder.appendingPathComponent("gate").path
        try script("list", toml: "", """
        case "$1" in
          new)
            n=0; while [ ! -f '\(gate)' ] && [ $n -lt 1500 ]; do sleep 0.02; n=$((n + 1)); done
            printf 'frame=\\ntype=form\\ntitle=New\\n\\nfield=a\\ntitle=A\\n' ;;
          *) printf 'button=new\\ntitle=New\\nscope=spot\\n\\nitem=a\\ntitle=Apple\\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openEntry?.spot.frameActions.isEmpty == false }
        let entry = try XCTUnwrap(model.openEntry)
        let action = try XCTUnwrap(entry.spot.frameActions.first { $0.id == "new" })
        model.openForm(action, on: SpotsModel.Target(entry: entry, item: nil))
        try await wait("the form call") { model.sheets["list"]?.calls.isEmpty == false }

        host.dismiss()
        FileManager.default.createFile(atPath: gate, contents: Data())

        try await wait("the end of the form call") { model.sheets["list"]?.calls.isEmpty == true }
        for _ in 0..<10 { await Task.yield() }
        XCTAssertNil(model.form)
    }

    func testASheetHoldsWhatItsScriptPrintsOnlyWhileItsOpenMotionRuns() async throws {
        try await openList()

        XCTAssertTrue(host.openings.contains("list"))
        XCTAssertNil(model.runs.opening.moving)
    }

    func testASheetThatOpensWhileAnotherShowsTakesItsPlaceWithNoCollapseAndNoCard() async throws {
        try await openList()
        try script("other", toml: "", "printf 'item=a\\ntitle=A\\n'")
        try await model.reloadOnPanel()
        try await wait("the open list") { model.transition.phase == .open }
        host.motions = []
        host.phases = []

        model.pushFirst("other", moving: true)

        try await wait("the other sheet") { model.openSheetID == "other" }
        XCTAssertEqual(model.transition.phase, .open)
        XCTAssertFalse(host.phases.contains(.closing))
        XCTAssertFalse(host.phases.contains(.ready))
        XCTAssertFalse(host.motions.contains(.grow(isOpen: false)))
    }

    func testASpotThatTheAPIOpensOpensInPlaceOfTheListWithNoCollapse() async throws {
        try script("build", toml: "", "printf 'item=g\\ntitle=Guide\\n'")
        try script("picker", toml: "", "printf 'item=new\\ntitle=New spot\\n'")
        try await model.reloadOnPanel()
        try model.files.config.change { $0.arrangement.set(isOnPanel: false, of: "build") }
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("picker")
        try await wait("the open list") { model.openSheetID == "picker" && model.transition.phase == .open }
        let entry = try XCTUnwrap(model.openEntry)
        host.motions = []
        host.phases = []

        XCTAssertEqual(entry.id, "picker")

        XCTAssertTrue(model.push(FlowSheet(spot: "build")))

        try await wait("the New spot sheet") { model.openSheetID == "build" }
        XCTAssertEqual(model.transition.phase, .open)
        XCTAssertFalse(host.phases.contains(.closing))
        XCTAssertFalse(host.phases.contains(.ready))
        XCTAssertFalse(host.motions.contains(.grow(isOpen: false)))
    }

    func testThePanelSearchFindsASpotByItsName() async throws {
        try script("list", toml: "", "printf 'item=a\\ntitle=Apple\\n'")
        try script("other", toml: "", "printf 'item=a\\ntitle=A\\n'")
        try await model.reloadOnPanel()

        model.search("oth")

        XCTAssertEqual(model.visible.map(\.id), ["other"])
    }

    func testAViewOfTheSpotDrawsAsANodeThatReadsItsKeysAndSendsAsItsPart() async throws {
        let calls = folder.appendingPathComponent("calls")
        let sheet = "frame=\\nclass=relative\\n\\nliquid=level\\nclass=absolute inset-0\\nvalue=0.72\\n\\ntext=words\\ntitle=72%%\\n"
        try script("parts", toml: "views = ['liquid.swift']", "if [ \"$1\" = show ]; then printf '\(sheet)'; else v=$(sed -n -e 's/^input\\.openspot\\.item=//p' -e 's/^input\\.openspot\\.value=//p' | head -n 1); echo \"$1${v:+ $v}\" >> '\(calls.path)'; fi")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.pushFirst("parts", moving: true)
        try await wait("the open sheet") { model.openSheetID == "parts" && model.openParts?.tree.node("level") != nil }

        let level = try XCTUnwrap(model.openParts?.tree.node("level"))
        XCTAssertEqual(level.source.map { URL(fileURLWithPath: $0).pathComponents.suffix(2) }, ["parts.spot", "liquid.swift"])
        XCTAssertEqual(level.values["value"], ["0.72"])
        XCTAssertEqual(model.openParts?.tree.children, ["level", "words"])

        model.setPart(try XCTUnwrap(model.openParts?.parts.first { $0.id == "level" }), to: "pour")
        try await wait("the send") { self.calls(in: calls).contains("level pour") }
    }

    private func openParts(_ sheet: String) async throws -> URL {
        let calls = folder.appendingPathComponent("calls")
        try script("parts", toml: "", "if [ \"$1\" = show ]; then printf '\(sheet)'; else v=$(sed -n -e 's/^input\\.openspot\\.item=//p' -e 's/^input\\.openspot\\.value=//p' | head -n 1); echo \"$1${v:+ $v}\" >> '\(calls.path)'; fi")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.pushFirst("parts", moving: true)
        try await wait("the open sheet") { model.openSheetID == "parts" && model.openParts != nil }
        return calls
    }

    private func calls(in file: URL) -> [String] {
        ((try? String(contentsOf: file, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    func testCommandReturnInAMultilineFieldPressesItsButtonAndCommandKOpensTheActions() async throws {
        let calls = try await openParts(
            "frame=\nclass=gap-part\\n\\nfield=describe\\ntype=multiline\\n\\nbutton=copy\\ntitle=Copy prompt\\nclass=bg-accent\\nshortcut=cmd+return\\nclose=false\\n\\n"
                + "button=guide\\ntitle=Read the guide\\nscope=spot\\n"
        )
        XCTAssertEqual(model.openParts?.selectedPart?.id, "describe")
        XCTAssertEqual(model.hint, "⌘⏎ Copy prompt   ⌘K Actions")
        model.setPart(try XCTUnwrap(model.openParts?.selectedPart), to: "Weather")

        XCTAssertTrue(model.handleKey(ActionKey(name: "return", isCommand: true)))
        try await wait("the press") { self.calls(in: calls).contains("copy") }
        XCTAssertEqual(model.openSheetID, "parts")

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        XCTAssertEqual(model.menu?.rows.map(\.title), ["Read the guide"])
    }

    func testReturnOpensAFocusedMenuAndPressesAFocusedButton() async throws {
        let calls = try await openParts(
            "frame=\nclass=gap-part\\n\\nchoice=look\\nvalue=a\\n\\noption=a\\ntitle=A\\n\\noption=b\\ntitle=B\\n\\n"
                + "field=key\\ntype=hotkey\\nvalue=option+c\\n\\nbox=foot\\nclass=flex-row gap-part\\n\\nbutton=make\\nparent=foot\\ntitle=Make\\n\\nbutton=play\\nparent=foot\\ntitle=Play\\n"
        )

        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        XCTAssertEqual(model.sheets["parts"]?.menuOpening?.part, "look")
        for name in ["down", "down", "right"] { XCTAssertTrue(model.handleKey(ActionKey(name: name))) }
        XCTAssertEqual(model.openParts?.selectedPart?.id, "play")
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))

        try await wait("the press of play") { self.calls(in: calls) == ["play"] }
    }

    func testAMenuThatAKeyOpenedIsForgottenWhenTheSheetCloses() async throws {
        _ = try await openParts("frame=\nclass=gap-part\\n\\nchoice=look\\nvalue=a\\n\\noption=a\\ntitle=A\\n\\noption=b\\ntitle=B\\n")
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        XCTAssertEqual(model.sheets["parts"]?.menuOpening?.part, "look")

        model.closeSheet(moving: false)

        XCTAssertNil(model.sheets["parts"]?.menuOpening)
    }

    func testAKeyPressedWhileTheShortcutRowOnlyHasTheFocusIsNotRecorded() async throws {
        let calls = try await openParts("frame=\nclass=gap-part\\n\\nfield=key\\ntype=hotkey\\nvalue=option+c\\n")

        XCTAssertEqual(model.openParts?.selectedPart?.id, "key")
        XCTAssertFalse(model.handleKey(ActionKey(name: "c", isCommand: true)))
        XCTAssertNil(model.recording)
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        XCTAssertEqual(model.recording, "key")
        model.stopRecording()
        XCTAssertEqual(self.calls(in: calls), [])
    }

    func testTheSideArrowsStepAFocusedSliderAndLeaveAFieldItsText() async throws {
        _ = try await openParts("frame=\nclass=gap-part\\n\\nfield=level\\ntype=slider\\nvalue=50\\n\\nfield=note\\nvalue=Hi\\n")

        XCTAssertFalse(model.handleKey(ActionKey(name: "right")))
        XCTAssertFalse(model.handleKey(ActionKey(name: "return")))
        XCTAssertFalse(model.handleKey(ActionKey(name: "down")))
        XCTAssertTrue(model.handleKey(ActionKey(name: "up")))
        XCTAssertTrue(model.handleKey(ActionKey(name: "right")))
        XCTAssertEqual(model.openParts?.parts.first?.value, "55")
        XCTAssertTrue(model.handleKey(ActionKey(name: "left")))
        XCTAssertTrue(model.handleKey(ActionKey(name: "left")))
        XCTAssertEqual(model.openParts?.parts.first?.value, "45")
        XCTAssertTrue(model.handleKey(ActionKey(name: "right", isCommand: true)))
        XCTAssertEqual(model.openParts?.parts.first?.value, "100")
        XCTAssertTrue(model.handleKey(ActionKey(name: "left", isCommand: true)))
        XCTAssertEqual(model.openParts?.parts.first?.value, "0")
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertFalse(model.handleKey(ActionKey(name: "left", isCommand: true)))
    }

    func testTheSideArrowsMoveAlongAPanelSheetUntilItsSearchHoldsText() async throws {
        try script("tiles", toml: "[on]\n\"openspot.sheet.text\" = true", "printf 'items=list\\nclass=grid grid-cols-3\\n\\nitem=a\\nparent=list\\ntitle=Apple\\n\\nitem=b\\nparent=list\\ntitle=Apricot\\n\\nitem=c\\nparent=list\\ntitle=Avocado\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.pushFirst("tiles", moving: true)
        try await wait("the tiles") { model.openSheetID == "tiles" && model.openItems?.shown.count == 3 }

        XCTAssertTrue(model.handleSearchKey(ActionKey(name: "right")))
        XCTAssertEqual(model.openItems?.selectedItem?.run, "b")
        XCTAssertTrue(model.handleSearchKey(ActionKey(name: "right", isCommand: true)))
        XCTAssertEqual(model.openItems?.selectedItem?.run, "c")
        XCTAssertTrue(model.handleSearchKey(ActionKey(name: "left", isCommand: true)))
        XCTAssertEqual(model.openItems?.selectedItem?.run, "a")

        model.search("a")
        try await wait("the typed text") { model.searchText == "a" }

        XCTAssertFalse(model.handleSearchKey(ActionKey(name: "left")))
        XCTAssertFalse(model.handleSearchKey(ActionKey(name: "right")))
        XCTAssertFalse(model.handleSearchKey(ActionKey(name: "left", isCommand: true)))
        XCTAssertFalse(model.handleSearchKey(ActionKey(name: "right", isCommand: true)))
        XCTAssertTrue(model.handleSearchKey(ActionKey(name: "down")))
    }

    func testDownOnTheLastRowReachesTheButtonBelowAndUpComesBack() async throws {
        let calls = try await openParts(
            "frame=\nclass=gap-part\\n\\nitems=list\\n\\nbutton=add\\ntitle=Add\\nclose=false\\n\\nitem=a\\nparent=list\\ntitle=A\\n\\nitem=b\\nparent=list\\ntitle=B\\n"
        )
        try await wait("the rows") { model.openItems?.shown.count == 2 }

        XCTAssertFalse(model.handleKey(ActionKey(name: "down")))
        XCTAssertTrue(model.handleSearchKey(ActionKey(name: "down")))
        XCTAssertEqual(model.openItems?.selectedItem?.run, "b")
        XCTAssertNil(model.openParts?.selectedPart)
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        XCTAssertEqual(model.openParts?.selectedPart?.id, "add")
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        try await wait("the press of add") { self.calls(in: calls) == ["add"] }
        XCTAssertTrue(model.handleKey(ActionKey(name: "up")))
        XCTAssertNil(model.openParts?.selectedPart)
        XCTAssertEqual(model.openItems?.selected, 1)
    }

    func testThePanelSearchFindsAGlobalSpotWithNoKeyBesideARowOfTheSameName() async throws {
        try script("apps", toml: "title = 'Apps'\nplaces = ['panel', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=shortcuts\\ntitle=Shortcuts\\n'")
        try script("shortcuts", toml: "title = 'Shortcuts'\nplaces = ['panel', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=daily\\ntitle=Daily\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()

        model.search("shortcuts")

        try await wait("the row of the app") { model.visible.contains { $0.id == "apps\nshortcuts" } }
        XCTAssertEqual(model.visible.map(\.id), ["shortcuts", "apps\nshortcuts"])
    }

    func testThePanelSearchFindsASpotThatOffersSearchAndItsRows() async throws {
        try script("settings", toml: "title = 'System Settings'\nplaces = ['panel', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=sound\\ntitle=Sound Settings\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()

        model.search("settings")

        try await wait("the row") { model.visible.contains { $0.id == "settings\nsound" } }
        XCTAssertEqual(model.visible.map(\.id), ["settings", "settings\nsound"])
    }

    func testASpotFoundByItsNameShowsNoRowOfItsOwnUnderTheResults() async throws {
        try await showAnswers()
        try script("new", toml: "title = 'New spot'\nanswers = 'last'\n[on]\nsearch = '.'\n[actions.open]\ntitle = 'Open'", #"t=$(sed -n 's/^input\.openspot\.query=//p'); printf 'item=%s\ntitle=Make a spot\n' "$t""#)
        try script("store", toml: "title = 'Store'\nanswers = 'last'\n[on]\nsearch = '.'", #"t=$(sed -n 's/^input\.openspot\.query=//p'); printf 'item=%s\ntitle=Look in the Store\n' "$t""#)
        try await model.reloadOnPanel()

        model.search("new spot")
        try await wait("the Store's row") { model.visible.contains { $0.id == "store\nnew spot" } }

        XCTAssertEqual(model.visible.map(\.id), ["new", "store\nnew spot"])
    }

    func testASpotThatAnswersEachSearchIsFoundByItsOwnName() async throws {
        try script("store", toml: "title = 'Store'\ndetail = 'Get spots'\nkeywords = ['store', 'get spots']\nanswers = 'last'\nplaces = []\n[on]\nsearch = '\\\\S'\n[actions.open]\ntitle = 'Open Store'", "[ \"$1\" = open ] && touch \"\(folder.path)/opened\"; true")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()

        model.search("store")
        try await wait("the Store itself") { model.visible.first?.id == "store" }
        model.selected = 0
        model.runSelected()

        try await wait("its open action") { FileManager.default.fileExists(atPath: self.folder.appendingPathComponent("opened").path) }
        XCTAssertFalse(try XCTUnwrap(model.entries.first { $0.id == "store" }).isOnPanel)
    }

    func testTypingBuildsTheCardsAsSearchedItemsOnce() async throws {
        try script("notes", toml: "title = 'Notes'", "true")
        try script("mail", toml: "title = 'Mail'", "true")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        let before = model.spotListBuilds

        for text in ["n", "no", "not", "note", "notes"] {
            model.search(text)
        }

        XCTAssertEqual(model.spotListBuilds - before, 1)
        XCTAssertEqual(model.visible.map(\.id), ["notes"])
    }

    func testAKeyInAFormOfOneChoiceTellsNoReaderOfTheFormsPlaceAndKind() async throws {
        try script("list", toml: "", """
        case "$1" in
          pick) printf 'frame=\\ntype=form\\ntitle=Pick\n\nchoice=shown\ntitle=Shown\ntype=multiple\nvalue=a\n\noption=a\ntitle=Apple\n\noption=b\ntitle=Banana\n' ;;
          *) printf 'button=pick\ntitle=Pick\nscope=spot\n\nitem=a\ntitle=Apple\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openEntry?.spot.frameActions.contains { $0.scope == .spot } == true }
        let entry = try XCTUnwrap(model.openEntry)
        model.openForm(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "pick" }), on: SpotsModel.Target(entry: entry, item: nil))
        try await wait("the form") { model.form != nil }
        XCTAssertNotNil(model.formRect)
        XCTAssertTrue(model.formHasChoices)
        XCTAssertTrue(model.formIsMultiple)
        nonisolated(unsafe) var changed = false
        withObservationTracking { _ = (model.formRect, model.formHasChoices, model.formIsMultiple, model.isMenuOpen, model.panelHeight) } onChange: { changed = true }

        model.search("b")
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))

        XCTAssertFalse(changed)
    }

    func testAMoveInTheActionsMenuTellsNoReaderOfACardsFocus() async throws {
        try script("weather", toml: "title = 'Weather'\n[actions.hot]\ntitle = 'Hot'\n[actions.cold]\ntitle = 'Cold'\n[on]\n\"openspot.sheet.open\" = true", ":")
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: "weather") }
        try await model.reloadOnPanel()
        model.isShown = true
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "weather" })
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        nonisolated(unsafe) var changed = false
        withObservationTracking { _ = model.focus(ofCard: 0) } onChange: { changed = true }

        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))

        XCTAssertFalse(changed)
    }

    func testAMoveInTheActionsMenuTellsNoReaderThatTheMenuIsOpen() async throws {
        try script("weather", toml: "title = 'Weather'\n[actions.hot]\ntitle = 'Hot'\n[actions.cold]\ntitle = 'Cold'\n[on]\n\"openspot.sheet.open\" = true", ":")
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: "weather") }
        try await model.reloadOnPanel()
        model.isShown = true
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "weather" })
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        XCTAssertTrue(model.isMenuOpen)
        nonisolated(unsafe) var changed = false
        withObservationTracking { _ = model.isMenuOpen } onChange: { changed = true }

        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))

        XCTAssertFalse(changed)
    }

    private func trackPanelAndField(_ told: @escaping @Sendable () -> Void) {
        withObservationTracking {
            let id = model.transition.id
            _ = (model.transition, model.fieldSheet, model.showsFieldDrop, model.isShown, model.isMenuOpen, model.menuContentHeight, model.menuFrame)
            _ = (model.panelHeight, model.formRect, model.formHasChoices, model.entries.first { $0.id == id })
            _ = SpotSheetCard.of(id, in: model)
            _ = model.sheets[id ?? ""].map { ($0.sheetRect, $0.showsField) }
            _ = model.transition.replaced.map { model.sheets[$0]?.sheetRect }
            _ = (model.isArranging, model.fieldDrop, model.entries.first { $0.id == id }?.state.title)
        } onChange: {
            told()
        }
    }

    func testAKeyInAFormTellsNeitherThePanelNorTheField() async throws {
        try script("list", toml: "", """
        case "$1" in
          pick) printf 'frame=\\ntype=form\\ntitle=Pick\n\nchoice=shown\ntitle=Shown\nvalue=a\n\noption=a\ntitle=Apple\n\noption=b\ntitle=Banana\n' ;;
          *) printf 'button=pick\ntitle=Pick\nscope=spot\n\nitem=a\ntitle=Apple\n' ;;
        esac
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("list")
        try await wait("the open list") { model.openSheetID == "list" && model.openEntry?.spot.frameActions.contains { $0.scope == .spot } == true }
        let entry = try XCTUnwrap(model.openEntry)
        model.openForm(try XCTUnwrap(entry.spot.frameActions.first { $0.id == "pick" }), on: SpotsModel.Target(entry: entry, item: nil))
        try await wait("the form") { model.form != nil }
        nonisolated(unsafe) var told = false
        trackPanelAndField { told = true }

        model.search("b")
        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))

        XCTAssertEqual(model.form?.draft.choices?.query, "b")
        XCTAssertFalse(told)
    }

    func testAKeyInTheSearchOfALongSheetTellsNeitherThePanelNorTheField() async throws {
        try script("fruit", toml: "", "for i in $(seq 1 50); do printf 'item=a%s\\ntitle=Apple %s\\n\\nitem=p%s\\ntitle=Pear %s\\n\\n' $i $i $i $i; done")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.press("fruit")
        try await wait("the open list") { model.openSheetID == "fruit" && model.openItems?.shown.count == 100 }
        try await wait("the end of the open motion") { model.transition.phase == .open }
        let rect = try XCTUnwrap(model.openSheet?.sheetRect)
        nonisolated(unsafe) var told = false
        trackPanelAndField { told = true }

        model.search("ap")

        try await wait("the found rows") { model.openItems?.shown.count == 50 }
        XCTAssertEqual(model.openSheet?.sheetRect, rect)
        XCTAssertEqual(model.openSheet?.showsField, true)
        XCTAssertFalse(told)
    }

    func testAKeyInTheActionsMenuTellsNeitherThePanelNorTheField() async throws {
        model.placeMenu(try await openWeatherMenu())
        try await wait("the grow") { model.menuSession?.phase != .opening }
        XCTAssertGreaterThan(model.menuContentHeight, 0)
        nonisolated(unsafe) var told = false
        trackPanelAndField { told = true }

        XCTAssertTrue(model.handleKey(ActionKey(name: "down")))
        model.searchMenu("e")

        XCTAssertFalse(told)
    }

    private func openWeatherMenu() async throws -> ActionMenuFrame {
        try script("weather", toml: "title = 'Weather'\n[actions.hot]\ntitle = 'Hot'\n[actions.cold]\ntitle = 'Cold'\n[on]\n\"openspot.sheet.open\" = true", ":")
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: true, of: "weather") }
        try await model.reloadOnPanel()
        model.isShown = true
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "weather" })
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let menu = try XCTUnwrap(model.menu)
        return ActionMenuFrame(item: CGRect(x: 16, y: 80, width: 80, height: 80), menu: menu, bounds: ActionMenuFrame.bounds(under: SpotTokens.panelTop))
    }

    func testTheBackdropUnderTheMenuGrowsOnTheOpenPressMotionAndALaterPlaceMovesNothing() async throws {
        let frame = try await openWeatherMenu()
        model.placeMenu(frame)
        XCTAssertEqual(model.menuFrame, frame)
        XCTAssertEqual(model.menuContentHeight, 0)
        let motions = host.motions.count

        try await wait("the grow") { model.menuSession?.phase != .opening }

        XCTAssertEqual(Array(host.motions.dropFirst(motions)).first, .grow(isOpen: true))
        XCTAssertEqual(model.menuContentHeight, frame.rect.maxY + SpotTokens.halo + SpotTokens.hintBlock)
        let grown = host.motions.count
        let scrolled = ActionMenuFrame(item: CGRect(x: 16, y: 40, width: 80, height: 80), menu: try XCTUnwrap(model.menu), bounds: ActionMenuFrame.bounds(under: SpotTokens.panelTop))
        model.placeMenu(scrolled)
        XCTAssertEqual(model.menuContentHeight, scrolled.rect.maxY + SpotTokens.halo + SpotTokens.hintBlock)
        XCTAssertEqual(host.motions.count, grown)
    }

    func testTheGrowOfTheFocusedCardMovesNoPlaceOfItsMenu() async throws {
        _ = try await openWeatherMenu()
        let card = try XCTUnwrap(model.menuCard)
        nonisolated(unsafe) var told = 0
        withObservationTracking { _ = model.menuCard } onChange: { told += 1 }

        try await wait("the grown menu") { model.menuSession?.isGrown == true }

        XCTAssertEqual(told, 0)
        XCTAssertEqual(model.menuCard, card)
    }

    func testTheBackdropUnderTheMenuFallsOnTheCloseMotionItself() async throws {
        let frame = try await openWeatherMenu()
        model.placeMenu(frame)
        try await wait("the grow") { model.menuSession?.phase != .opening }
        host.heldEnds = []
        let motions = host.motions.count

        model.closeMenu()

        XCTAssertEqual(model.menuContentHeight, 0)
        XCTAssertEqual(Array(host.motions.dropFirst(motions)), [.grow(isOpen: false)])
        host.heldEnds?.forEach { $0() }
        XCTAssertNil(model.menuFrame)
        XCTAssertEqual(model.menuContentHeight, 0)
    }

    func testASheetThatOpensOverTheMenuClosesItFirstInTheUpdateThatShowsTheSheet() async throws {
        try script("notes", toml: "title = 'Notes'", "printf 'item=a\\ntitle=A\\n'")
        model.placeMenu(try await openWeatherMenu())
        try await wait("the grow") { model.menuSession?.phase != .opening }
        let motions = host.motions.count

        model.open("notes")
        try await wait("the open") { model.transition.phase == .open }

        XCTAssertNil(model.menu)
        XCTAssertEqual(model.menuContentHeight, 0)
        let shown = try XCTUnwrap(host.phases.dropFirst(motions).firstIndex { $0 != .closed })
        XCTAssertEqual(host.motions[shown - 1], .grow(isOpen: false))
        XCTAssertNil(host.motions[shown])
    }

    func testWithNoSheetThePanelsFootIsThePanelsFootOpenOrClosed() async throws {
        try script("weather", toml: "title = 'Weather'", "true")
        try await model.reloadOnPanel()

        XCTAssertEqual(model.windowFoot, WindowFoot(closed: model.panelHeight, open: model.panelHeight))
    }

    func testAMenuThatFoldsAsASheetOpensGivesItsFootToTheSheetsStart() async throws {
        try script("notes", toml: "title = 'Notes'", "printf 'item=a\\ntitle=A\\n'")
        let frame = try await openWeatherMenu()
        model.placeMenu(frame)
        try await wait("the grow") { model.menuSession?.phase != .opening }
        let menuFoot = frame.rect.maxY + SpotTokens.halo + SpotTokens.hintBlock
        host.heldEnds = []

        model.open("notes")
        try await wait("the open motion") { model.transition.phase == .opening }

        let sheet = try XCTUnwrap(model.sheets["notes"]?.sheetRect)
        XCTAssertEqual(model.windowFoot.closed, max(model.panelHeight, menuFoot))
        XCTAssertEqual(model.pushFoot, WindowFoot(closed: model.panelHeight, open: sheet.height + 2 * SpotTokens.halo + SpotTokens.hintBlock))
        XCTAssertEqual(model.windowFoot.open, sheet.height + 2 * SpotTokens.halo + SpotTokens.hintBlock)
        while let end = host.heldEnds?.first {
            host.heldEnds?.removeFirst()
            end()
        }
        XCTAssertEqual(model.menuContentHeight, 0)
    }

    func testAWriteOfTheMenuSessionMakesNoChangeOfItsOwn() async throws {
        model.placeMenu(try await openWeatherMenu())
        try await wait("the grow") { model.menuSession?.phase != .opening }
        XCTAssertGreaterThan(model.menuContentHeight, 0)
        let changes = host.motions.count

        model.menuSession = nil

        XCTAssertEqual(host.motions.count, changes)
    }

    func testAMenuThatFoldsUnderAnOpeningSheetShrinksItsFootInAChangeOfItsOwnAtTheEndOfItsClose() async throws {
        try script("notes", toml: "title = 'Notes'", "printf 'item=a\\ntitle=A\\n'")
        model.placeMenu(try await openWeatherMenu())
        try await wait("the grow") { model.menuSession?.phase != .opening }
        host.heldEnds = []

        model.open("notes")
        try await wait("the open motion") { model.transition.phase == .opening }
        XCTAssertGreaterThan(model.menuContentHeight, 0)
        let writes = host.menuFootWrites.count
        while let end = host.heldEnds?.first {
            host.heldEnds?.removeFirst()
            end()
        }

        XCTAssertNil(model.menuSession)
        XCTAssertEqual(model.menuContentHeight, 0)
        XCTAssertEqual(host.menuFootWrites.dropFirst(writes).map(\.motion), [.grow(isOpen: false)])
        XCTAssertEqual(host.menuFootWrites.dropFirst(writes).map(\.depth), [0])
    }

    func testTheBackdropUnderTheMenuGoesWhenAMenuWithNoRowsTakesThePlaceOfAClosingOne() async throws {
        let frame = try await openWeatherMenu()
        model.placeMenu(frame)
        try await wait("the grow") { model.menuSession?.phase != .opening }
        host.heldEnds = []
        model.closeMenu()

        model.menuSession = nil
        host.heldEnds?.forEach { $0() }

        XCTAssertNil(model.menuFrame)
        XCTAssertEqual(model.menuContentHeight, 0)
    }

    func testTheHintOfThePanelKeepsItsWordsAndTellsNoReaderWhileTheyStayTheSame() async throws {
        try script("notes", toml: "title = 'Notes'", "true")
        try script("mail", toml: "title = 'Mail'", "true")
        try await model.reloadOnPanel()
        model.isShown = true
        model.followHint()
        XCTAssertEqual(model.panelHint, HintWords(model.hint))
        XCTAssertFalse(model.panelHint.groups.isEmpty)
        nonisolated(unsafe) var told = false
        withObservationTracking { _ = (model.panelHint, model.sheetHint) } onChange: { told = true }

        let takes = model.hintTakes
        model.selected = 1
        try await wait("the hint taken again") { model.hintTakes > takes }

        XCTAssertEqual(model.panelHint, HintWords(model.hint))
        XCTAssertFalse(told)
    }

    func testTheHintOfThePanelTurnsToTheWordsOfEditSpotsOnTheEditsMotion() async throws {
        try script("notes", toml: "title = 'Notes'", "true")
        try await model.reloadOnPanel()
        model.isShown = true
        model.followHint()
        let panel = model.panelHint

        model.arrange()

        try await wait("the words of Arrange") { model.panelHint == HintWords(model.hint) && model.panelHint != panel }
        XCTAssertEqual(host.joinedHints.last, .move)
        XCTAssertFalse(host.motions.contains(.fade))
    }

    func testThePressThatStartsEditingWritesTheHintInTheEditsUpdate() async throws {
        try script("notes", toml: "title = 'Notes'", "true")
        try await model.reloadOnPanel()
        model.isShown = true
        model.followHint()
        let panel = model.panelHint

        model.arrange()

        XCTAssertNotEqual(model.panelHint, panel)
        XCTAssertEqual(model.panelHint, HintWords(model.hint))
        XCTAssertEqual(host.motions.last, .move)
        XCTAssertEqual(host.joinedHints.last, .move)
    }

    func testThePressThatClosesASheetWritesTheHintOfThePanelInItsOwnUpdate() async throws {
        try await openList()
        model.followHint()
        let sheet = model.sheetHint
        XCTAssertEqual(sheet, HintWords(model.hint))

        XCTAssertTrue(model.stepBack())

        XCTAssertNil(model.openSheetID)
        XCTAssertNotEqual(model.panelHint, sheet)
        XCTAssertEqual(model.panelHint, HintWords(model.hint))
    }

    func testAPressThatLeavesTheHintTheSameTellsNoReaderOfIt() async throws {
        try script("notes", toml: "title = 'Notes'", "true")
        try script("mail", toml: "title = 'Mail'", "true")
        try await model.reloadOnPanel()
        model.isShown = true
        model.followHint()
        await hopsEnd()
        nonisolated(unsafe) var told = false
        withObservationTracking { _ = (model.panelHint, model.sheetHint) } onChange: { told = true }
        let key = try center(of: 1).y == center(of: 0).y ? "right" : "down"
        let changes = host.motions.count

        let takes = await hintTakes { _ = model.handleSearchKey(ActionKey(name: key)) }

        XCTAssertEqual(model.selected, 1)
        XCTAssertEqual(takes, 1)
        XCTAssertFalse(told)
        XCTAssertEqual(host.motions.count, changes)
    }

    func testASearchThatFindsNothingNeverLetsAnUpdateSeeThePlacementsOfCardsTheListNoLongerHolds() async throws {
        try script("notes", toml: "title = 'Notes'", "true")
        try script("mail", toml: "title = 'Mail'", "true")
        try script("maps", toml: "title = 'Maps'", "true")
        try await model.reloadOnPanel()
        model.isShown = true
        model.followHint()

        model.query = "zzz"

        XCTAssertEqual(host.disagreements, 0)
    }

    private func followThreeCards() async throws {
        try script("notes", toml: "title = 'Notes'", "true")
        try script("mail", toml: "title = 'Mail'", "true")
        try script("maps", toml: "title = 'Maps'", "true")
        try await model.reloadOnPanel()
        model.isShown = true
        model.followHint()
        await hopsEnd()
    }

    private func hopsEnd() async {
        await Task { @MainActor in }.value
    }

    private func hintTakes(during press: () -> Void) async -> Int {
        let takes = model.hintTakes
        press()
        await hopsEnd()
        return model.hintTakes - takes
    }

    private func center(of index: Int) throws -> CGPoint {
        let rect = try XCTUnwrap(model.placements.first { $0.index == index }).rect
        return CGPoint(x: rect.midX, y: rect.midY)
    }

    func testAKeyThatMovesTheSelectionWorksTheHintOutOnce() async throws {
        try await followThreeCards()
        let key = try center(of: 1).y == center(of: 0).y ? "right" : "down"

        let takes = await hintTakes { _ = model.handleSearchKey(ActionKey(name: key)) }

        XCTAssertNotEqual(model.selected, 0)
        XCTAssertEqual(takes, 1)
    }

    func testOpeningSettingsWorksTheHintOutOnceByTheEndOfThePress() async throws {
        try script("keys", toml: "title = 'Keys'", "printf 'item=a\\ntitle=Apple\\n'")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("config"), withIntermediateDirectories: true)
        try "[[spots]]\nid = \"keys\"\nkey = \"cmd+,\"\n".write(to: folder.appendingPathComponent("config/config.toml"), atomically: true, encoding: .utf8)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.followHint()
        await hopsEnd()
        let takes = model.hintTakes

        XCTAssertTrue(model.handleKey(ActionKey(name: ",", isCommand: true)))

        XCTAssertEqual(model.hintTakes - takes, 1)
        XCTAssertEqual(model.panelHint, HintWords(model.hint))
    }

    func testAPointerMoveThatLeavesTheSelectionWorksNothingOut() async throws {
        try await followThreeCards()
        let point = try center(of: 0)

        let takes = await hintTakes { model.point(at: .panel(point)) }

        XCTAssertEqual(model.selected, 0)
        XCTAssertEqual(takes, 0)
    }

    func testAPointerMoveThatChangesTheSelectionWorksTheHintOutOnce() async throws {
        try await followThreeCards()
        let point = try center(of: 1)

        let takes = await hintTakes { model.point(at: .panel(point)) }

        XCTAssertEqual(model.selected, 1)
        XCTAssertEqual(takes, 1)
    }

    func testAKeystrokeInTheFieldWorksTheHintOutOnce() async throws {
        try await followThreeCards()
        model.selected = 1
        await hopsEnd()

        let takes = await hintTakes { model.search("zzz") }

        XCTAssertEqual(takes, 1)
        XCTAssertEqual(model.panelHint, HintWords(model.hint))
    }

    func testEnteringAndLeavingEditSpotsEachWorkTheHintOutOnceInTheEditsOwnTransaction() async throws {
        try await followThreeCards()
        let writes = host.hintWrites.count
        let joined = host.joinedHints.count

        let begin = await hintTakes { model.arrange() }
        let end = await hintTakes { model.endArranging() }

        XCTAssertEqual(begin, 1)
        XCTAssertEqual(end, 1)
        XCTAssertEqual(host.hintWrites.count, writes)
        XCTAssertEqual(Array(host.joinedHints.dropFirst(joined)), [.move, .move])
    }

    func testThePanelShowsNoBackdropWhileItArrangesThePanel() async throws {
        try await followThreeCards()
        XCTAssertTrue(model.showsBackdrop)

        model.arrange()
        XCTAssertFalse(model.showsBackdrop)
        model.endArranging()

        XCTAssertTrue(model.showsBackdrop)
    }

    func testLeavingEditSpotsByACutStillFadesTheHintInAChangeOfItsOwn() async throws {
        try await followThreeCards()
        model.arrange()
        await hopsEnd()
        let writes = host.hintWrites.count

        model.endArranging(moving: false)

        XCTAssertEqual(host.hintWrites.dropFirst(writes).map(\.motion), [.fade])
        XCTAssertEqual(model.panelHint, HintWords(model.hint))
    }

    func testLeavingEditSpotsWithTheThirdCardSelectedWritesTheHintInTheEditsOwnTransaction() async throws {
        try await followThreeCards()
        model.arrange()
        model.selected = 2
        await hopsEnd()
        let writes = host.hintWrites.count

        let joined = host.joinedHints.count

        model.endArranging()

        XCTAssertEqual(host.hintWrites.count, writes)
        XCTAssertEqual(Array(host.joinedHints.dropFirst(joined)), [.move])
        XCTAssertEqual(model.panelHint, HintWords(model.hint))
    }

    func testACutSheetWritesTheHintInTheCutsOwnTransaction() async throws {
        try await openList()
        model.followHint()
        await hopsEnd()
        model.fieldDrop = SpotDrop(paths: [folder.path], folder: folder)
        let writes = host.hintWrites.count
        let joined = host.joinedHints.count

        model.closeSheet(moving: false)

        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(host.hintWrites.count, writes)
        XCTAssertEqual(Array(host.joinedHints.dropFirst(joined)), [nil])
        XCTAssertEqual(model.panelHint, HintWords(model.hint))
    }

    func testAMovingCloseWritesTheHintInTheClosesOwnTransaction() async throws {
        try await openList()
        model.followHint()
        await hopsEnd()
        let writes = host.hintWrites.count
        let joined = host.joinedHints.count

        model.closeSheet(moving: true)

        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(host.hintWrites.count, writes)
        XCTAssertEqual(Array(host.joinedHints.dropFirst(joined)), [.grow(isOpen: false)])
        XCTAssertEqual(model.panelHint, HintWords(model.hint))
    }

    func testATypedLetterWritesItsHintOutsideAnyTransaction() async throws {
        try await followThreeCards()
        let writes = host.hintWrites.count
        let before = model.panelHint

        let takes = await hintTakes { model.search("zzz") }

        XCTAssertEqual(takes, 1)
        XCTAssertNotEqual(model.panelHint, before)
        XCTAssertEqual(model.panelHint, HintWords(model.hint))
        XCTAssertEqual(host.hintWrites.count, writes)
    }

    func testAListThatArrivesFromASpotsRunWithNoPressUpdatesTheHint() async throws {
        try script("list", toml: "", "sleep 0.3; printf 'item=a\\ntitle=Apple\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.followHint()
        model.press("list")
        try await wait("the open sheet") { model.openSheetID == "list" }
        let empty = model.sheetHint

        try await wait("the hint of the list") { model.openItems?.shown.count == 1 && model.sheetHint == HintWords(model.hint) && model.sheetHint != empty }
    }

    func testTheSameTextOfTheSearchFindsNothingAgain() async throws {
        try script("notes", toml: "title = 'Notes'", "true")
        try await model.reloadOnPanel()
        model.query = "no"
        let before = model.visibleUpdates

        model.query = "no"

        XCTAssertEqual(model.visibleUpdates, before)
    }

    func testNewRowsOfACardOnThePanelWithNoSearchFindNothingAgain() async throws {
        try script("notes", toml: "title = 'Notes'", "true")
        try await model.reloadOnPanel()
        let before = model.visibleUpdates

        model.sheets["notes"]?.list = ItemList(items: [SpotItem(title: "A", run: "a")])

        XCTAssertEqual(model.visibleUpdates, before)
        XCTAssertEqual(model.visible.map(\.id), ["notes"])
    }

    func testAStateThatTakesACardOffThePanelHidesItWithNoSearch() async throws {
        try script("notes", toml: "title = 'Notes'", "true")
        await model.reload()

        model.sheets["notes"]?.state = SpotState(title: "Notes", isOnPanel: false)

        XCTAssertEqual(model.visible.map(\.id), [])
    }

    func testAChangedTitleOfACardIsFoundOnTheNextKey() async throws {
        try script("mood", toml: "title = 'Calm'\n[on]\n\"openspot.panel.open\" = true", "printf 'frame=\\ntitle=Stormy\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.search("c")
        XCTAssertEqual(model.visible.map(\.id), ["mood"])
        model.panelWillShow()
        try await wait("the read title") { model.sheets["mood"]?.state.title == "Stormy" }

        model.search("st")

        XCTAssertEqual(model.visible.map(\.id), ["mood"])
    }

    func testAFrameThatKeepsTheTextOfACardBuildsNoSearchedItems() async throws {
        try script("mood", toml: "title = 'Calm'\n[on]\n\"openspot.panel.open\" = true", "printf 'frame=\\ntitle=Stormy\nvalue=%s\n' \"$(date +%N)\"")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        let sheet = try XCTUnwrap(model.sheets["mood"])
        try await wait("the read title") { sheet.state.title == "Stormy" && sheet.answered != nil }
        model.search("s")
        let builds = model.spotListBuilds
        let answered = sheet.answered

        sheet.show(need: .change)
        try await wait("the next answer") { sheet.answered != answered && sheet.answered != nil }
        model.search("st")

        XCTAssertEqual(model.spotListBuilds, builds)
        XCTAssertEqual(model.visible.map(\.id), ["mood"])
    }

    func testAFrameOfAKeySheetThatKeepsItsKeysReadsNoConfig() async throws {
        try script("move", toml: "title = 'Move'\n[actions.left]\ntitle = 'Left side'", ":")
        try await model.reloadOnPanel()
        let sheet = try XCTUnwrap(model.sheets["move"])
        sheet.show(need: .change)
        try await wait("the keys") { sheet.answered != nil }
        let holds = host.held.count
        let answered = sheet.answered

        sheet.show(need: .change)
        try await wait("the next answer") { sheet.answered != answered && sheet.answered != nil }

        XCTAssertEqual(host.held.count, holds)
    }

    private func showAnswers(slow: String = "none") async throws {
        let body = #"in=$(cat); t=$(printf '%s\n' "$in" | sed -n 's/^input\.openspot\.query=//p'); it=$(printf '%s\n' "$in" | sed -n 's/^input\.openspot\.item=//p'); case "$t" in \#(slow)) sleep 0.5 ;; esac; case "$1" in search) [ -n "$t" ] && printf 'item=%s\ntitle=Is %s\ndetail=Read %s\n' "$t" "$t" "$t" ;; press) \#(TestSpot.toast) "Picked $it" ;; esac"#
        try script("calc", toml: "title = 'Calc'\n[on]\nsearch = '^[0-9]'", body)
        model.runs.api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        try script("notes", toml: "title = 'Notes 2'", "printf 'item=a\\ntitle=A\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
    }

    func testAKeyBuildsItsSearchOnceForTheCardsAndEachSpotThatAnswers() async throws {
        try await showAnswers()
        try script("sum", toml: "title = 'Sum'\n[on]\nsearch = '^[0-9]'", ":")
        try await model.reloadOnPanel()
        let builds = model.runs.searchBuilds

        model.search("2")

        XCTAssertEqual(model.runs.searchBuilds, builds + 1)
    }

    func testASpotAnswersThePanelSearchFirstWhileItsPatternMatchesTheText() async throws {
        try await showAnswers()

        model.search("2")
        try await wait("the answer") { model.visible.first?.id == "calc\n2" }
        XCTAssertEqual(model.visible.map(\.id), ["calc\n2", "notes"])
        XCTAssertEqual(model.visible.first?.state.title, "Is 2")
        XCTAssertEqual(model.visible.first?.state.subtitle, "Read 2")

        model.search("notes")
        XCTAssertEqual(model.visible.map(\.id), ["notes"])

        model.search("")
        XCTAssertFalse(model.visible.contains { $0.id.hasPrefix("calc") })
    }

    func testASpotWithAnswersLastAnswersUnderTheResults() async throws {
        try await showAnswers()
        try script("make", toml: "title = 'Make'\nanswers = 'last'\n[on]\nsearch = '.'", #"in=$(cat); t=$(printf '%s\n' "$in" | sed -n 's/^input\.openspot\.query=//p'); printf 'item=%s\ntitle=Make\n' "$t""#)
        try await model.reloadOnPanel()

        model.search("notes")
        try await wait("the last answer") { model.visible.last?.id == "make\nnotes" }

        XCTAssertEqual(model.visible.map(\.id), ["notes", "make\nnotes"])
        XCTAssertEqual(model.selectedEntry?.id, "notes")
    }

    func testAnAnswerThatDrawsALargeCardTakesTwoFullRowsAndAPressSendsItsValue() async throws {
        let body = #"in=$(cat); t=$(printf '%s\n' "$in" | sed -n 's/^input\.openspot\.query=//p'); it=$(printf '%s\n' "$in" | sed -n 's/^input\.openspot\.item=//p'); case "$1" in search) printf 'frame=\n\nnumber=answer\nclass=large:flex\ntitle=%s\nvalue=14\n' "$t" ;; press) \#(TestSpot.toast) "Picked $it" ;; esac"#
        try script("calc", toml: "title = 'Calc'\nanswers = 'card'\n[on]\nsearch = '^[0-9]'", body)
        model.runs.api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        try script("notes", toml: "title = 'Notes 2'", "printf 'item=a\\ntitle=A\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()

        model.search("2")
        try await wait("the answer card") { model.visible.first?.id == "calc\n14" }

        XCTAssertEqual(model.placements.map(\.size), [.large, .strip])
        XCTAssertEqual(model.visible.first?.state.face.answerSize, .large)
        model.runSelected()
        try await wait("the toast of the pick") { host.confirms.contains("Picked 14") }
    }

    func testReturnOnAnAnswerSendsThePressWithinThePress() async throws {
        let body = #"in=$(cat); t=$(printf '%s\n' "$in" | sed -n 's/^input\.openspot\.query=//p'); case "$1" in search) printf 'frame=\n\nnumber=answer\nclass=large:flex\ntitle=%s\nvalue=14\n' "$t" ;; esac"#
        try script("calc", toml: "title = 'Calc'\nanswers = 'card'\n[on]\nsearch = '^[0-9]'", body)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.search("2")
        try await wait("the answer card") { model.visible.first?.id == "calc\n14" }

        model.runSelected()

        XCTAssertEqual(model.sheets["calc"]?.calls.contains(where: \.isAct), true)
    }

    func testAnAnswerIsOneCardOnlyWhenItsManifestAsksForCards() async throws {
        let body = #"in=$(cat); t=$(printf '%s\n' "$in" | sed -n 's/^input\.openspot\.query=//p'); printf 'frame=\n\nnumber=answer\nclass=large:flex\ntitle=%s\nvalue=14\n' "$t""#
        try script("calc", toml: "title = 'Calc'\n[on]\nsearch = '^[0-9]'", body)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()

        model.search("2")
        try await wait("the answer row") { model.visible.first?.id == "calc\nanswer" }

        XCTAssertNil(model.visible.first?.item?.card)
    }

    func testEachKeyMatchesEachAnswersPatternOnce() async throws {
        try script("calc", toml: "title = 'Calc'\n[on]\nsearch = '^[0-9]'", "true")
        try script("units", toml: "title = 'Units'\n[on]\nsearch = '[0-9] ?(km|mi)'", "true")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        let before = model.answerMatches.count

        for text in ["1", "12", "12 k", "12 km", "12 kmh"] {
            model.search(text)
        }

        XCTAssertEqual(model.answerMatches.count - before, 10)
    }

    func testTheLastAnswerStaysUntilTheNewestTextIsAnswered() async throws {
        try await showAnswers(slow: "12")

        model.search("1")
        try await wait("the first answer") { model.visible.first?.id == "calc\n1" }
        model.search("12")
        XCTAssertEqual(model.visible.first?.id, "calc\n1")
        try await wait("the newer answer") { model.visible.first?.id == "calc\n12" }
    }

    func testAPickOfAnAnswerCallsItsSpotWithTheRow() async throws {
        try await showAnswers()

        model.search("7")
        try await wait("the answer") { model.visible.first?.id == "calc\n7" }
        model.runSelected()

        try await wait("the toast of the pick") { host.confirms.contains("Picked 7") }
    }

    func testAnAnswerIsAskedAgainWhenThePanelShowsAgain() async throws {
        let calls = folder.appendingPathComponent("calls").path
        let body = #"in=$(cat); t=$(printf '%s\n' "$in" | sed -n 's/^input\.openspot\.query=//p'); [ "$1" = search ] && [ -n "$t" ] && echo x >> '\#(calls)' && printf 'item=%s\ntitle=Call %s\n' "$t" "$(wc -l < '\#(calls)' | tr -d ' ')""#
        try script("calc", toml: "title = 'Calc'\n[on]\nsearch = '^[0-9]'", body)
        model.runs.api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.search("2")
        try await wait("the first answer") { model.visible.first?.state.title == "Call 1" }

        model.panelDidHide()
        XCTAssertFalse(model.visible.contains { $0.id == "calc\n2" })
        model.panelWillShow()

        try await wait("the answer asked again") { model.visible.first?.state.title == "Call 2" }
    }

    func testReturnOnAnAnswerThatIsNotYetNewWaitsForTheNewest() async throws {
        try await showAnswers(slow: "12")
        model.search("1")
        try await wait("the first answer") { model.visible.first?.id == "calc\n1" }

        model.search("12")
        model.runSelected()

        try await wait("the pick of the newest answer") { host.confirms.contains("Picked 12") }
        XCTAssertFalse(host.confirms.contains("Picked 1"))
    }

    func testReturnOnAKeptRowOfASlowInlineSpotWaitsForTheNewestAnswer() async throws {
        model.runs.api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        try FileManager.default.createDirectory(at: spots.appendingPathComponent("calc.spot"), withIntermediateDirectories: true)
        try """
        export default {
          async search({ "openspot.query": text }) {
            if (text === "12") { const end = Date.now() + 300; while (Date.now() < end) {} }
            return `item=${text}\\ntitle=Is ${text}\\n`
          },
          async press({ "openspot.item": item }) { openspot.call(["toast", `Picked ${item}`]) },
        }
        """.writeInline(to: spots.spotFile("calc", extension: "js"), toml: "title = 'Calc'\n[on]\nsearch = '^[0-9]'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.search("1")
        try await wait("the first answer") { model.visible.first?.id == "calc\n1" }

        model.search("12")
        XCTAssertEqual(model.visible.first?.id, "calc\n1")
        model.runSelected()

        try await wait("the pick of the newest answer") { host.confirms.contains("Picked 12") }
        XCTAssertFalse(host.confirms.contains("Picked 1"))
    }

    func testAClosingPickClosesOnTheSheetItHadAndShowsTheSpotsNewSheetAfter() async throws {
        try script("cup", toml: "title = 'Cup'\nstay = true\n[on]\n\"openspot.sheet.open\" = true", """
        while IFS= read -r line; do
          case "$line" in
            call=*) call=${line#call=}; set -- ;;
            arg=*) set -- "$@" "${line#arg=}" ;;
            '')
              [ -n "$call" ] || continue
              if [ "$1" = press ]; then
                printf 'item=off\\ntitle=Turn off\\n\\nitem=a\\ntitle=Apple\\n---\\ncall=%s\\n---\\nframe=\\ndetail=On\\n---\\n' "$call"
              else
                printf 'call=%s\\n---\\nitem=a\\ntitle=Apple\\n---\\nend=%s\\n---\\n' "$call" "$call"
              fi
              call=
              ;;
          esac
        done
        """)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.press("cup")
        try await wait("the open sheet") { model.openSheetID == "cup" && model.openItems?.shown.map(\.title) == ["Apple"] }

        model.runItem(try XCTUnwrap(model.openItems?.shown.first))

        try await wait("the close") { host.dismissals == 1 }
        XCTAssertEqual(host.rowsAtDismissal, [["Apple"]])
        try await wait("the new sheet") { model.sheets["cup"]?.list.all.map(\.title) == ["Turn off", "Apple"] }
    }

    func testAStayingSpotAnswersTheKeptTextWhenThePanelShowsAgain() async throws {
        try script("calc", toml: "title = 'Calc'\nstay = true\n[on]\nsearch = '^[0-9]'", """
        while IFS= read -r line; do
          case "$line" in call=*) call=${line#call=}; text= ;; input.openspot.query=*) text=${line#input.openspot.query=} ;; esac
          [ -n "$line" ] || { [ -n "$text" ] && printf 'end=%s\\n\\nitem=%s\\ntitle=%s\\n---\\n' "$call" "$text" "$text" || printf 'end=%s\\n---\\n' "$call"; }
        done
        """)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.search("5")
        try await wait("the answer") { model.visible.first?.id == "calc\n5" }

        model.panelWillHide()
        model.panelDidHide()
        model.panelWillShow()

        try await wait("the answer again") { model.visible.first?.id == "calc\n5" }
    }

    func testAnAnswerLeavesTheFailureOfTheSpotsRead() async throws {
        let body = #"in=$(cat); t=$(printf '%s\n' "$in" | sed -n 's/^input\.openspot\.query=//p'); [ -n "$t" ] || { echo 'Openspot cannot read.' >&2; exit 1; }; printf 'item=%s\ntitle=%s\n' "$t" "$t""#
        try script("calc", toml: "title = 'Calc'\n[on]\n\"openspot.panel.open\" = true\nsearch = '^[0-9]'", body)
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        try await wait("the failure of the read") { model.sheets["calc"]?.failure != nil }

        model.search("2")

        try await wait("the answer") { model.visible.first?.id == "calc\n2" }
        XCTAssertNotNil(model.sheets["calc"]?.failure)
    }

    func testAKeyShowsTheSymbolOfItsCommandOrElseOfItsScriptForAMoment() async throws {
        try script("move", toml: "icon = 'macwindow'\n[actions.left]\ntitle = 'Left side'\nicon = 'rectangle.lefthalf.inset.filled'\n[actions.plain]\ntitle = 'Plain'", "true")
        try await model.reloadOnPanel()
        model.flashPause = .milliseconds(50)
        let shortcut = try XCTUnwrap(Shortcut(text: "ctrl+left"))

        model.press(GlobalKey(spot: "move", command: "left", shortcut: shortcut))
        XCTAssertEqual(model.flashSymbol, "rectangle.lefthalf.inset.filled")
        model.press(GlobalKey(spot: "move", command: "plain", shortcut: shortcut))
        XCTAssertEqual(model.flashSymbol, "macwindow")

        try await wait("the end of the flash") { model.flashSymbol == nil }
    }

    func testTheMenuBarShowsAPressedCommandOverAToastAndAToastOverItsIcon() async throws {
        try script("move", toml: "icon = 'macwindow'\n[actions.left]\ntitle = 'Left side'\nicon = 'rectangle.lefthalf.inset.filled'", "true")
        try await model.reloadOnPanel()

        XCTAssertNil(model.menuBarSymbol(during: nil))
        XCTAssertEqual(model.menuBarSymbol(during: .confirm), ToastKind.confirm.symbol)
        XCTAssertEqual(model.menuBarSymbol(during: .failure), ToastKind.failure.symbol)
        XCTAssertNil(model.menuBarSymbol(during: .work))

        model.press(GlobalKey(spot: "move", command: "left", shortcut: try XCTUnwrap(Shortcut(text: "ctrl+left"))))

        XCTAssertEqual(model.menuBarSymbol(during: .failure), "rectangle.lefthalf.inset.filled")
    }

    func testAnOpenKeyShowsThePanelWithTheSheetOfItsSpot() async throws {
        try script("list", toml: "", "printf 'item=a\\ntitle=Apple\\n'")
        try await model.reloadOnPanel()

        model.press(GlobalKey(spot: "list", act: .open, trigger: .key(try XCTUnwrap(Shortcut(text: "ctrl+option+l")))))

        try await wait("the open list") { model.openSheetID == "list" && host.shows == 1 }
    }

    func testASheetOpenedWhileThePanelIsHiddenGrowsFromTheFieldOnceThePanelShows() async throws {
        try script("list", toml: "", "printf 'item=a\\ntitle=Apple\\n'")
        try await model.reloadOnPanel()
        XCTAssertFalse(model.isShown)

        XCTAssertTrue(model.open("list"))

        try await wait("the open list") { model.openSheetID == "list" }
        try await wait("the grow of the sheet") { host.motions.contains(.grow(isOpen: true)) }
        XCTAssertEqual(host.shows, 1)
    }

    func testAKeyOfAScriptThatIsGoneShowsNothing() async throws {
        try await model.reloadOnPanel()

        model.press(GlobalKey(spot: "gone", command: "left", shortcut: try XCTUnwrap(Shortcut(text: "ctrl+left"))))

        XCTAssertNil(model.flashSymbol)
    }

    func testAShowOfASpotOpensThePanelWithItsCardSelected() async throws {
        try script("one", toml: "", "echo")
        try script("two", toml: "", "echo")

        let shown = await model.reveal("one")

        XCTAssertTrue(shown)

        XCTAssertEqual(host.shows, 1)
        XCTAssertEqual(model.selectedEntry?.id, "one")
        let shown2 = await model.reveal("three")
        XCTAssertFalse(shown2)
    }

    func testTheAPIOpensASheetWithThePanelHiddenAndNoSpotForAnUnknownID() async throws {
        try script("list", toml: "", "printf 'item=a\\ntitle=Apple\\n'")
        try await model.reloadOnPanel()

        XCTAssertFalse(model.push(FlowSheet(spot: "gone")))
        XCTAssertTrue(model.push(FlowSheet(spot: "list")))

        XCTAssertEqual(host.shows, 1)
        try await wait("the sheet") { model.openSheetID == "list" }
    }

    func testAKeyOfTheConfigOpensTheSheetOfItsSpotFromThePanelAndFromEditSpots() async throws {
        let new = spots.spotFile("new")
        try "#!/bin/sh\nprintf 'item=g\\ntitle=Guide\\n'\n".writeScript(to: new, toml: "")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("config"), withIntermediateDirectories: true)
        try "[[spots]]\nid = \"new\"\npanel = false\nkey = \"cmd+n\"\n".write(to: folder.appendingPathComponent("config/config.toml"), atomically: true, encoding: .utf8)
        try await model.reloadOnPanel()
        model.isShown = true

        XCTAssertTrue(model.handleKey(ActionKey(name: "n", isCommand: true)))
        try await wait("the New spot sheet") { model.openSheetID == "new" }

        model.closeSheet(moving: false)
        model.arrange()
        XCTAssertTrue(model.handleKey(ActionKey(name: "n", isCommand: true)))
        XCTAssertFalse(model.isArranging)
        try await wait("the New spot sheet from Arrange") { model.openSheetID == "new" }
    }

    func testAKeywordFindsASpotAndEditPanelStartsEditSpotsWithTheSearchCleared() async throws {
        try script("store", toml: "title = 'Spots'\nkeywords = ['edit spots']", "true")
        try await model.reloadOnPanel()

        model.query = "edit spots"
        XCTAssertEqual(model.visible.first?.id, "store")

        model.arrange()
        XCTAssertTrue(model.isArranging)
        XCTAssertEqual(model.query, "")
    }


    func testASwitchWithCloseTrueClosesThePanelAfterItSends() async throws {
        let calls = try await openParts("frame=\\nclass=gap-part\\n\\nswitch=vpn\\ntitle=VPN\\nvalue=false\\nclose=true\\n\\nswitch=wifi\\ntitle=Wi-Fi\\nvalue=false\\n")

        model.setPart(try XCTUnwrap(model.openParts?.parts.first { $0.id == "wifi" }), to: "true")
        try await wait("the first send") { self.calls(in: calls).contains("wifi true") }
        XCTAssertEqual(host.dismissals, 0)
        model.setPart(try XCTUnwrap(model.openParts?.parts.first { $0.id == "vpn" }), to: "true")

        try await wait("the second send") { self.calls(in: calls).contains("vpn true") }
        XCTAssertEqual(host.dismissals, 1)
    }

    func testUpOnTheFirstRowSelectsThePartAboveTheItems() async throws {
        _ = try await openParts("frame=\\nclass=gap-part\\n\\nswitch=vpn\\ntitle=VPN\\nvalue=false\\n\\nitems=list\\n\\nitem=a\\nparent=list\\ntitle=A\\n\\nitem=b\\nparent=list\\ntitle=B\\n")
        try await wait("the rows") { self.model.openItems?.shown.count == 2 }

        XCTAssertTrue(model.handleKey(ActionKey(name: "up")))

        XCTAssertEqual(model.openParts?.selectedPart?.id, "vpn")
        model.search("b")
        XCTAssertNil(model.openParts?.selectedPart)
    }
}
