import XCTest
@testable import OpenspotCore

@MainActor
final class FlowNavigationTests: PanelCase {
    func testARowThatOpensAPagePushesItAndKeepsThePanelOpen() async throws {
        try await openList()

        try await openPage()

        XCTAssertEqual(model.flow.current, FlowSheet(spot: "list", route: "a"))
        XCTAssertEqual(model.openSheetID, "list")
        XCTAssertEqual(host.dismissals, 0)
    }

    func testBackShowsTheSheetBeforeAtOnceAndForwardShowsThePageAgain() async throws {
        try await openList()
        try await openPage()

        XCTAssertTrue(model.handleKey(back))
        try await wait("the sheet before") { self.titles == ["A"] }
        XCTAssertEqual(model.flow.ahead, FlowSheet(spot: "list", route: "a"))

        XCTAssertTrue(model.handleKey(forward))
        try await wait("the page again") { self.titles == ["Detail a"] }
    }

    func testEscClearsTheSearchThenStepsBackThenClosesTheSheet() async throws {
        try await openList()
        try await openPage()
        model.search("de")

        XCTAssertTrue(model.handleKey(escape))
        XCTAssertEqual(model.searchText, "")
        XCTAssertTrue(model.handleKey(escape))
        try await wait("the sheet before") { self.titles == ["A"] }
        XCTAssertEqual(model.openSheetID, "list")
        XCTAssertTrue(model.handleKey(escape))

        try await wait("the panel") { self.model.openSheetID == nil }
        XCTAssertNil(model.flow.current)
    }

    func testCommandEscGoesToThePanelFromAPageAndTheSpotShowsItsFirstSheetNextTime() async throws {
        try await openList()
        try await openPage()

        XCTAssertTrue(model.handleKey(toPanel))

        try await wait("the panel") { self.model.openSheetID == nil }
        XCTAssertNil(model.flow.current)
        XCTAssertNil(model.runsByID["list"]?.route)
    }

    func testClosingASheetEndsItsFlowInTheSameUpdateAsItsMotion() async throws {
        try await openList()
        try await openPage()
        nonisolated(unsafe) var toldOutsideAChange = false
        let host = host
        withObservationTracking { _ = model.flowEdges } onChange: { MainActor.assumeIsolated { toldOutsideAChange = host?.isChanging == false } }

        XCTAssertTrue(model.handleKey(toPanel))

        try await wait("the panel") { self.model.openSheetID == nil }
        XCTAssertFalse(toldOutsideAChange)
        XCTAssertEqual(model.flowEdges, FlowEdges())
    }

    func testASpotThatOpensAnotherPushesItAndBackComesHome() async throws {
        try await openList()

        XCTAssertTrue(model.push(FlowSheet(spot: "other")))
        try await wait("the other sheet") { self.model.openSheetID == "other" && self.titles == ["Other"] }

        XCTAssertTrue(model.handleKey(back))
        try await wait("the first sheet") { self.model.openSheetID == "list" && self.titles == ["A"] }
        XCTAssertEqual(model.flow.ahead, FlowSheet(spot: "other"))
    }

    func testAPageOpensFromOutsideTheSpot() async throws {
        try await openList()

        XCTAssertTrue(model.push(FlowSheet(spot: "list", route: "a")))

        try await wait("the page") { self.titles == ["Detail a"] }
        try await wait("the step to settle") { self.model.flowEdges.from == nil && self.model.flowEdges.titles(on: .behind) == ["List"] }
        XCTAssertEqual(model.flow.current?.title, "A")
        XCTAssertEqual(model.flow.pages, [FlowSheet(spot: "list"), FlowSheet(spot: "list", route: "a")])
    }

    func testTheTextOfAnOpenerFillsTheFieldAndComesToShowAsTheQuery() async throws {
        try script("notes", toml: "title = 'Notes'\n\n\(TestSpot.sheet)", """
        query=$(\(TestSpot.input("query")))
        printf 'item=a\\ntitle=%s\\n' "${query:-none}"
        """)
        await model.reload()

        XCTAssertTrue(model.open(FlowSheet(spot: "notes", query: "milk")))

        try await wait("the sheet of the query") { self.model.openSheetID == "notes" && self.model.runsByID["notes"]?.list.all.map(\.title) == ["milk"] }
        XCTAssertEqual(model.searchText, "milk")
    }

    func testEscClosesAFormOpenedWithWordsAndEachLaterOpenOfIt() async throws {
        try script("form", toml: "title = 'Form'\n\n\(TestSpot.sheet)", """
        query=$(\(TestSpot.input("query")))
        printf 'frame=\\nclass=gap-inner\\n\\nfield=describe\\nvalue=%s\\n' "$query"
        """)
        await openPanel()

        for query in ["milk", nil] {
            XCTAssertTrue(model.open(FlowSheet(spot: "form", query: query)))
            try await wait("the form") { self.model.openSheetID == "form" && self.model.openParts?.parts.first?.value == "milk" }
            XCTAssertEqual(model.searchText, "")

            XCTAssertTrue(model.handleKey(escape))

            XCTAssertNil(model.openSheetID)
        }
    }

    func testEachOpenOfAFormWithWordsShowsItsOwnWords() async throws {
        try script("form", toml: "title = 'Form'\n\n\(TestSpot.sheet)", """
        query=$(\(TestSpot.input("query")))
        printf 'frame=\\nclass=gap-inner\\n\\nfield=describe\\nvalue=%s\\n' "$query"
        """)
        await openPanel()

        for query in ["milk", "tea"] {
            XCTAssertTrue(model.open(FlowSheet(spot: "form", query: query)))
            try await wait("the form of \(query)", seconds: 10) { self.model.openParts?.parts.first?.value == query }
            XCTAssertTrue(model.handleKey(escape))
        }
    }

    func testAFormOpenedWithNewWordsWhileItsLastShowStillRunsShowsTheNewWords() async throws {
        let gate = folder.appendingPathComponent("gate").path
        try script("form", toml: "title = 'Form'\n\n\(TestSpot.sheet)", """
        query=$(\(TestSpot.input("query")))
        echo "$query" >> '\(folder.appendingPathComponent("asked").path)'
        [ "$query" = tea ] || while [ ! -e '\(gate)' ]; do sleep 0.02; done
        printf 'frame=\\nclass=gap-inner\\n\\nfield=describe\\nvalue=%s\\n' "$query"
        """)
        await openPanel()
        XCTAssertTrue(model.open(FlowSheet(spot: "form", query: "milk")))
        try await wait("the first show") { self.log("asked").contains("milk") }

        XCTAssertTrue(model.open(FlowSheet(spot: "form", query: "tea")))
        FileManager.default.createFile(atPath: gate, contents: nil)

        try await wait("the form of tea", seconds: 10) { self.model.openParts?.parts.first?.value == "tea" }
    }

    func testTheHintOfAPageSaysThatEscGoesBack() async throws {
        try script("info", toml: "", """
        page=$(\(TestSpot.input("route")))
        if [ -n "$page" ]; then printf 'frame=\\nclass=gap-inner\\n\\ntext=detail\\nvalue=Detail\\n'; else printf 'frame=\\nclass=gap-inner\\n\\ntext=first\\nvalue=First\\n\\nbox=list\\nrole=list\\n\\nitem=a\\nparent=list\\ntitle=A\\naction=route push a\\n'; fi
        """)
        await openPanel()
        model.press("info")
        try await wait("the first sheet") { self.model.openParts?.parts.first?.title == "First" }
        XCTAssertTrue(model.push(FlowSheet(spot: "info", route: "a")))

        try await wait("the page of parts") { self.model.openParts?.parts.first?.title == "Detail" }

        XCTAssertEqual(model.hint.text, "Esc Back")
    }

    func testAStepSwapsThePageAtThePressAndHoldsACopyOfThePageItLeaves() async throws {
        try await openList()
        host.heldEnds = []

        XCTAssertTrue(model.push(FlowSheet(spot: "list", route: "a")))

        XCTAssertEqual(model.runsByID["list"]?.route, "a")
        let held = try XCTUnwrap(model.flowEdges.leavingPage)
        XCTAssertEqual(held.list.shown.map(\.title), ["A"])
        XCTAssertEqual(held.rect, model.flowEdges.from)
        XCTAssertEqual(model.flowEdges.room(around: try XCTUnwrap(model.runsByID["list"]?.sheetRect)), held.rect)
    }

    func testAHeldPageGivesWhatItDrewAtThePressAndTakesNoActWhileTheLivePageReadsTheModel() async throws {
        try await openList()
        host.heldEnds = []

        XCTAssertTrue(model.push(FlowSheet(spot: "list", route: "a")))

        let page = try XCTUnwrap(model.flowEdges.leavingPage)
        let held = SheetContent(page: page)
        let live = model.sheetContent(of: try XCTUnwrap(model.sheetEntry("list")))
        XCTAssertEqual(held.list, page.list)
        XCTAssertEqual(held.state, page.state)
        XCTAssertEqual(held.selection(), page.selection)
        XCTAssertNil(held.form)
        XCTAssertNil(held.recording)
        XCTAssertNil(held.create())
        XCTAssertFalse(held.takesFiles)
        XCTAssertEqual(live.list, model.runsByID["list"]?.list)
        XCTAssertNotEqual(live.list, held.list)
    }

    func testPressesDuringAStepWaitForItThenMakeOneStepToTheNewestPage() async throws {
        try await openList()
        host.heldEnds = []
        XCTAssertTrue(model.push(FlowSheet(spot: "list", route: "a")))
        try await wait("the step to move") { self.model.flowEdges.isMoving }

        XCTAssertTrue(model.handleKey(back))
        XCTAssertTrue(model.handleKey(forward))
        XCTAssertTrue(model.handleKey(back))

        XCTAssertEqual(model.runsByID["list"]?.route, "a")
        let ends = host.heldEnds ?? []
        host.heldEnds = nil
        host.edgeChanges = []
        ends.forEach { $0() }
        try await wait("one step to the newest page") { self.model.runsByID["list"]?.route == nil && self.model.flowEdges.from == nil }
        XCTAssertEqual(model.flowEdges.titles(on: .ahead), ["A"])
        XCTAssertEqual(host.edgeChanges.filter { $0.motion == .grow(isOpen: true) }.count, 1)
    }

    func testAPressStartsItsStepOnceTheStepBeforeIsLogicallyCompleteThoughItsAnimationStillRuns() async throws {
        try await openList()
        host.heldRemovals = []
        XCTAssertTrue(model.push(FlowSheet(spot: "list", route: "a")))
        try await wait("the step to move") { self.model.flowEdges.isMoving }

        XCTAssertTrue(model.handleKey(back))

        try await wait("the back step at the press") { self.model.runsByID["list"]?.route == nil }
        let removals = host.heldRemovals ?? []
        host.heldRemovals = nil
        removals.forEach { $0() }
        try await wait("the back step to settle") { self.model.flowEdges.from == nil && self.model.flowEdges.titles(on: .ahead) == ["A"] }
    }

    func testBackPutsThePageItLeavesInABarAheadThatAClickGoesForwardTo() async throws {
        try await openList()
        try await openPage()

        XCTAssertTrue(model.handleKey(back))

        try await wait("the bar ahead") { self.model.flowEdges.titles(on: .ahead) == ["A"] && self.model.flowEdges.from == nil }
        XCTAssertEqual(model.flowEdges.titles(on: .behind), [])
        XCTAssertTrue(model.forward(steps: 1))
        try await wait("the page again") { self.titles == ["Detail a"] && self.model.flowEdges.titles(on: .behind) == ["List"] }
    }

    func testBackGrowsTheSheetOutOfTheLineBehindAndThePageLeftGoesIntoALineAhead() async throws {
        try await openList()
        try await openPage()
        try await wait("the step to settle") { self.model.flowEdges.from == nil }
        host.edgeChanges = []

        XCTAssertTrue(model.handleKey(back))

        try await wait("the step to settle") { self.model.flowEdges.from == nil && self.model.flowEdges.titles(on: .ahead) == ["A"] }
        let start = try XCTUnwrap(host.edgeChanges.first?.edges)
        XCTAssertEqual(start.sheetStart, .bar(.behind, 0))
        XCTAssertTrue(start.sheetStartsOnMark)
        XCTAssertEqual(start.leaving, .bar(.ahead, 0))
        XCTAssertFalse(start.edges.contains { $0.sheet == FlowSheet(spot: "list") })
        XCTAssertEqual(start.leavingEdge?.sheet, FlowSheet(spot: "list", route: "a"))
        XCTAssertEqual(start.coming, .behind)
        XCTAssertEqual(host.edgeChanges.last?.edges.coming, .some(nil))
    }

    func testAPushGrowsThePageOutOfANewLineAheadOnTheSheetMotionOnceItsRowsAreInAndTheSheetItLeavesGlidesBehind() async throws {
        try await openList()
        host.edgeChanges = []

        try await openPage()

        try await wait("the step to settle") { self.model.flowEdges.from == nil && self.model.flowEdges.titles(on: .behind) == ["List"] }
        let start = try XCTUnwrap(host.edgeChanges.first?.edges)
        XCTAssertEqual(start.sheetStart, .bar(.ahead, 0))
        XCTAssertFalse(start.sheetStartsOnMark)
        XCTAssertEqual(start.leaving, .bar(.behind, 0))
        XCTAssertNil(host.edgeChanges.first { $0.edges.edges.contains { $0.sheet == FlowSheet(spot: "list", route: "a") } })
        XCTAssertEqual(start.coming, .ahead)
        XCTAssertEqual(host.edgeChanges.last?.edges.coming, .some(nil))
        let list = FlowSheet(spot: "list")
        let places = host.edgeChanges.map { $0.edges.edges.first { $0.sheet == list }?.place }
        XCTAssertEqual(places.first, .stand(try XCTUnwrap(start.from)))
        XCTAssertTrue(places.dropFirst().allSatisfy { $0 == .bar(.behind, 0) })
        XCTAssertEqual(host.edgeChanges.map(\.motion), [nil, .grow(isOpen: true), nil])
        XCTAssertEqual(host.edgeChanges.map(\.edges.isMoving), [false, true, false])
        XCTAssertEqual(host.edgeChanges.first { $0.motion == .grow(isOpen: true) }?.rows, ["Detail a"])
    }

    func testEscPopsThePageSoNothingWaitsAheadAndItLeavesNoLine() async throws {
        try await openList()
        try await openPage()
        try await wait("the step to settle") { self.model.flowEdges.from == nil }
        host.edgeChanges = []

        XCTAssertTrue(model.handleKey(escape))

        try await wait("the step to settle") { self.titles == ["A"] && self.model.flowEdges.from == nil }
        XCTAssertEqual(model.flow.pages, [FlowSheet(spot: "list")])
        XCTAssertEqual(model.flowEdges.titles(on: .ahead), [])
        XCTAssertEqual(host.edgeChanges.first?.edges.leaving, .line(.ahead))
        XCTAssertTrue(model.handleKey(forward))
        XCTAssertEqual(model.flow.index, 0)
    }

    func testEachSheetBehindHasATitleAndAClickOnItsEdgeGoesBackToIt() async throws {
        try await openList()
        try await openPage()
        XCTAssertTrue(model.push(FlowSheet(spot: "other")))
        try await wait("the other sheet") { self.model.openSheetID == "other" && self.titles == ["Other"] }

        try await wait("the bars behind") { self.model.flowEdges.titles(on: .behind) == ["A", "List"] }

        XCTAssertTrue(model.back(steps: 2))
        try await wait("the first sheet") { self.model.openSheetID == "list" && self.titles == ["A"] }
        try await wait("no bar behind") { self.model.flowEdges.titles(on: .behind) == [] }
        XCTAssertEqual(model.flowEdges.titles(on: .ahead), ["A", "Other"])
    }

    func testAnotherSpotOfTheFlowMovesOnTheSheetMotionAndItsSheetBeforeGlidesIntoTheBarBehind() async throws {
        try await openList()
        host.edgeChanges = []

        XCTAssertTrue(model.push(FlowSheet(spot: "other")))

        try await wait("the step to settle") { self.model.openSheetID == "other" && self.model.flowEdges.from == nil && self.model.flowEdges.titles(on: .behind) == ["List"] }
        let list = FlowSheet(spot: "list")
        let places = host.edgeChanges.compactMap { change in change.edges.edges.first { $0.sheet == list }.map { (change.motion, $0.place) } }
        XCTAssertEqual(places.first?.1, .stand(try XCTUnwrap(host.edgeChanges.first?.edges.from)))
        XCTAssertEqual(places.dropFirst().first?.0, .grow(isOpen: true))
        XCTAssertEqual(places.last?.1, .bar(.behind, 0))
    }

    func testOpenStartsANewFlowWithNothingBehind() async throws {
        try await openList()
        try await openPage()

        XCTAssertTrue(model.open("other"))

        try await wait("the other spot") { self.model.openSheetID == "other" && self.titles == ["Other"] }
        XCTAssertEqual(model.flow.pages, [FlowSheet(spot: "other")])
        XCTAssertNil(model.runsByID["list"]?.route)
    }

    func testASheetWithNoCardGrowsFromTheFieldAndShrinksBackIntoIt() async throws {
        try script("hidden", toml: "", "printf 'item=h\\ntitle=Hidden\\n'")
        _ = try model.files.config.change { $0.arrangement.set(isOnPanel: false, of: "hidden") }
        await openPanel()
        XCTAssertNil(SpotSheetCard.of("hidden", in: model))

        XCTAssertTrue(model.open("hidden"))
        try await wait("the open sheet") { self.model.transition.phase == .open && self.titles == ["Hidden"] }
        XCTAssertTrue(host.motions.contains(.grow(isOpen: true)))

        model.closeSheet(moving: true)
        XCTAssertTrue(host.motions.contains(.grow(isOpen: false)))
    }

    func testAnOpenKeyStartsANewFlowWithNothingBehind() async throws {
        try await openList()
        try await openPage()

        model.press(GlobalKey(spot: "other", act: .open, trigger: .key(try XCTUnwrap(Shortcut(text: "ctrl+h")))))

        try await wait("the other spot") { self.model.openSheetID == "other" && self.titles == ["Other"] }
        XCTAssertEqual(model.flow.pages, [FlowSheet(spot: "other")])
        try await wait("no bar behind") { self.model.flowEdges.from == nil && self.model.flowEdges.titles(on: .behind) == [] }
    }

    func testARunForgetsWhatEachPageShowedOnceThePageLeavesTheFlow() async throws {
        try await openList()
        try await openPage()
        XCTAssertTrue(model.handleKey(back))
        try await wait("the page kept") { self.model.runsByID["list"]?.pageStates.map(\.route) == ["a"] }

        XCTAssertTrue(model.handleKey(toPanel))

        try await wait("the panel") { self.model.openSheetID == nil }
        XCTAssertEqual(model.runsByID["list"]?.pageStates.count, 0)
    }

    func testAnItemWithARouteOpensItAtOnceWithNoCallAndOneThatReplacesTakesThePlaceOfThePage() async throws {
        let calls = folder.appendingPathComponent("calls")
        try script("routes", toml: "title = 'Routes'", """
        echo "$1" >> '\(calls.path)'
        page=$(\(TestSpot.input("route")))
        case "$page" in
          '') printf 'item=a\\ntitle=A\\naction=route push photo/1 --title Photo\\n' ;;
          photo/1) printf 'item=b\\ntitle=B\\naction=route push photo/2 --replace\\n' ;;
          *) printf 'item=x\\ntitle=Detail %s\\n' "$page" ;;
        esac
        """)
        await openPanel()
        model.press("routes")
        try await wait("the first sheet") { self.titles == ["A"] }

        model.runSelectedItem()
        try await wait("the photo") { self.titles == ["B"] }
        XCTAssertEqual(model.flow.current, FlowSheet(spot: "routes", route: "photo/1", title: "Photo"))
        model.runSelectedItem()

        try await wait("the next photo") { self.titles == ["Detail photo/2"] }
        XCTAssertEqual(model.flow.pages, [FlowSheet(spot: "routes"), FlowSheet(spot: "routes", route: "photo/2", title: "B")])
        let said = try String(contentsOf: calls, encoding: .utf8).split(separator: "\n")
        XCTAssertEqual(said, ["show", "show", "show"])
    }

    func testAPageThatReplacesTheShownOneKeepsItUntilItsAnswerArrivesAndKeepsThePressedPart() async throws {
        let gate = folder.appendingPathComponent("gate")
        try script("ranges", toml: "title = 'Ranges'", """
        page=$(\(TestSpot.input("route")))
        if [ "$page" = week ]; then while [ ! -e '\(gate.path)' ]; do sleep 0.02; done; fi
        printf 'frame=\\n\\nbutton=week\\ntitle=Week\\naction=route push week --replace\\nclose=false\\n\\nbox=opens\\nrole=list\\n\\nitem=a\\nparent=opens\\ntitle=Of %s\\n' "${page:-today}"
        """)
        await openPanel()
        model.press("ranges")
        try await wait("the first page") { self.model.transition.phase == .open && self.titles == ["Of today"] && !self.model.isStepping }
        let run = try XCTUnwrap(model.runsByID["ranges"])
        run.focusPart("week")
        let rect = run.sheetRect
        let steps = host.edgeChanges.count

        model.push(FlowSheet(spot: "ranges", route: "week"), replace: true)

        XCTAssertEqual(model.flow.pages, [FlowSheet(spot: "ranges", route: "week")])
        XCTAssertEqual(titles, ["Of today"])
        XCTAssertEqual(run.panel?.holdsParts, true)
        XCTAssertEqual(run.sheetRect, rect)
        try Data().write(to: gate)
        try await wait("the next page") { self.titles == ["Of week"] }
        XCTAssertEqual(run.selectedPart?.id, "week")
        XCTAssertEqual(run.sheetRect, rect)
        XCTAssertNil(model.flowEdges.from)
        XCTAssertFalse(host.edgeChanges.dropFirst(steps).contains { $0.edges.isMoving })
    }

    func testASheetThatTheAnswerCarriesShowsInThePressAndTakesTheNewerAnswer() async throws {
        let gate = folder.appendingPathComponent("gate")
        try script("ranges", toml: "title = 'Ranges'", carriedRanges(week: "while [ ! -e '\(gate.path)' ]; do sleep 0.02; done"))
        try await openRanges()
        let run = try XCTUnwrap(model.runsByID["ranges"])
        run.focusPart("week")

        model.push(FlowSheet(spot: "ranges", route: "week"), replace: true)

        XCTAssertEqual(titles, ["Of week, carried"])
        XCTAssertEqual(run.panel?.holdsParts, true)
        XCTAssertEqual(run.selectedPart?.id, "week")
        XCTAssertFalse(run.list.isLoading)
        try Data().write(to: gate)
        try await wait("the newer answer") { self.titles == ["Of week"] }
        XCTAssertEqual(run.selectedPart?.id, "week")
    }

    func testASheetThatTheAnswerCarriesTakesTheTitleOfItsPush() async throws {
        try script("ranges", toml: "title = 'Ranges'", carriedRanges(week: "sleep 20"))
        try await openRanges()

        model.push(FlowSheet(spot: "ranges", route: "week", title: "The week"), replace: true)

        XCTAssertEqual(titles, ["Of week, carried"])
        XCTAssertEqual(model.runsByID["ranges"]?.sheetState.title, "The week")
    }

    func testASheetThatTheAnswerCarriesStaysWhenItsNewerAnswerFails() async throws {
        try script("ranges", toml: "title = 'Ranges'", carriedRanges(week: "exit 1"))
        try await openRanges()

        model.push(FlowSheet(spot: "ranges", route: "week"), replace: true)

        try await wait("the failure") { self.model.runsByID["ranges"]?.list.hasFailed == true }
        XCTAssertEqual(titles, ["Of week, carried"])
    }

    private func carriedRanges(week: String) -> String {
        """
        page=$(\(TestSpot.input("route")))
        if [ "$page" = week ]; then \(week); fi
        printf 'frame=\\n'
        [ -n "$page" ] || printf '%s\\n' 'sheet=frame=week\\n\\nbutton=week\\ntitle=Week\\n\\nbox=opens\\nrole=list\\n\\nitem=a\\nparent=opens\\ntitle=Of week, carried'
        printf '\\nbutton=week\\ntitle=Week\\naction=route push week --replace\\nclose=false\\n\\nbox=opens\\nrole=list\\n\\nitem=a\\nparent=opens\\ntitle=Of %s\\n' "${page:-today}"
        """
    }

    private func openRanges() async throws {
        await openPanel()
        model.press("ranges")
        try await wait("the first page") { self.model.transition.phase == .open && self.titles == ["Of today"] && !self.model.isStepping }
    }

    func testAPageThatReplacesTheShownOneAndFailsLeavesNothingOfIt() async throws {
        try script("ranges", toml: "title = 'Ranges'", """
        page=$(\(TestSpot.input("route")))
        if [ "$page" = week ]; then exit 1; fi
        printf 'item=a\\ntitle=Today\\n'
        """)
        await openPanel()
        model.press("ranges")
        try await wait("the first page") { self.model.transition.phase == .open && self.titles == ["Today"] && !self.model.isStepping }

        model.push(FlowSheet(spot: "ranges", route: "week"), replace: true)

        try await wait("the failure") { self.model.runsByID["ranges"]?.list.hasFailed == true }
        XCTAssertEqual(titles, [])
    }

    func testAnItemWithAQueryPutsItInTheFieldOnTheSamePageAndRunsNoPress() async throws {
        try script("words", toml: "title = 'Words'\n[on]\n\"openspot.sheet.text\" = true", """
        case "$1" in
          press) echo press >> '\(folder.appendingPathComponent("presses").path)' ;;
          *) text=$(\(TestSpot.input("value"))); printf 'item=a\\ntitle=A %s\\naction=panel type "spot:clipboard " --clear\\n' "$text" ;;
        esac
        """)
        await openPanel()
        model.press("words")
        try await wait("the sheet") { self.titles == ["A "] }

        model.runSelectedItem()

        try await wait("the words in the field") { self.model.searchText == "spot:clipboard " && self.titles == ["A spot:clipboard "] }
        XCTAssertEqual(model.flow.pages, [FlowSheet(spot: "words")])
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("presses").path))
    }

    func testAnItemWithTheWordsOfItsRouteOpensThePageWithThemTypedAndBackKeepsNone() async throws {
        try script("words", toml: "title = 'Words'\n[on]\n\"openspot.sheet.text\" = true", """
        input=$(cat)
        page=$(printf '%s' "$input" | \(TestSpot.input("route")))
        text=$(printf '%s' "$input" | \(TestSpot.input("value")))
        case "$page" in
          '') printf 'item=a\\ntitle=A\\naction=route push span --query "on:2026-11-26 "\\n' ;;
          *) printf 'item=x\\ntitle=Span %s\\n' "$text" ;;
        esac
        """)
        await openPanel()
        model.press("words")
        try await wait("the first sheet") { self.titles == ["A"] }

        model.runSelectedItem()

        try await wait("the span") { self.titles == ["Span on:2026-11-26"] && self.model.searchText == "on:2026-11-26 " }
        XCTAssertEqual(model.flow.current, FlowSheet(spot: "words", route: "span"))
        XCTAssertNil(model.flow.current?.query)
        XCTAssertNil(model.flow.pages.first?.query)
    }
}
