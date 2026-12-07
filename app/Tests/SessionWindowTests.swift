import XCTest
@testable import OpenspotCore

@MainActor
final class SessionWindowTests: PanelCase {
    private var clock = FakeClock()
    private let close = ActionKey(name: "w", isCommand: true)
    private let earlier = ActionKey(name: "{", isCommand: true, isShift: true)
    private let later = ActionKey(name: "}", isCommand: true, isShift: true)

    override func setUp() async throws {
        try await super.setUp()
        let files = model.files
        model.quit()
        model = SpotsModel(host: host, files: files, runs: SpotRuns(opening: SheetOpening(motionLength: motionLength), clock: clock.value, stopPause: stopPause, timeline: files.timeline))
        host.model = model
        try script("parts", toml: "title = 'Parts'", "printf 'frame=\\nclass=gap-inner\\n\\ntext=a\\nvalue=A\\n'")
        try script("other", toml: "title = 'Other'", "printf 'item=o\\ntitle=Other\\n'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        try await waitForSessions()
    }

    private func waitForSessions() async throws {
        try await wait("the read of the sessions") { self.model.sessionRead == .idle }
    }

    private func visit(_ id: String, for seconds: TimeInterval = 3) async throws {
        model.pushFirst(id, moving: true)
        try await wait("the open \(id)") { self.model.openSheetID == id && self.model.transition.phase == .open }
        clock.advance(by: seconds)
        XCTAssertTrue(model.handleKey(escape))
        try await wait("the panel after \(id)") { self.model.openSheetID == nil }
    }

    private func walk(_ key: ActionKey, to id: String?) async throws {
        XCTAssertTrue(model.handleKey(key))
        try await wait("the sheet \(id ?? "none")") { self.model.openSheetID == id && self.model.transition.phase != .opening }
    }

    func testCommandBracketOnThePanelBringsBackTheSheetThatEscLeft() async throws {
        try await visit("other")

        try await walk(earlier, to: "other")
    }

    func testAQuickLookIsNotKept() async throws {
        try await visit("other", for: 0.5)

        XCTAssertFalse(model.handleKey(earlier))
        XCTAssertNil(model.openSheetID)
    }

    func testCommandBracketWalksBackThroughTheVisitsAndForwardToThePanel() async throws {
        try await visit("other")
        try await visit("parts")

        try await walk(earlier, to: "parts")
        try await walk(earlier, to: "other")
        try await walk(later, to: "parts")
        try await walk(later, to: nil)
    }

    func testARepeatVisitOfTheSamePlaceIsKeptOnce() async throws {
        try await visit("other")
        try await visit("other")

        try await walk(earlier, to: "other")
        XCTAssertTrue(model.handleKey(earlier))
        XCTAssertEqual(model.openSheetID, "other")
        XCTAssertEqual(model.window.stops.count, 1)
    }

    func testAVisitComesBackAfterCommandWAndAReopen() async throws {
        model.pushFirst("other", moving: true)
        try await wait("the open other") { self.model.openSheetID == "other" }
        clock.advance(by: 3)
        XCTAssertTrue(model.handleKey(close))
        model.isShown = true
        model.panelWillShow()
        XCTAssertNil(model.openSheetID)
        try await waitForSessions()

        try await walk(earlier, to: "other")
    }

    func testARunMakesAQuickVisitWorthKeeping() async throws {
        model.pushFirst("other", moving: true)
        try await wait("the open other") { self.model.openSheetID == "other" }
        model.noteRun()
        XCTAssertTrue(model.handleKey(escape))
        try await wait("the panel") { self.model.openSheetID == nil }

        try await walk(earlier, to: "other")
    }

    private var visits: [TimelineEntry] {
        model.runs.timeline.list(Timeline.Query(spots: [SpotsModel.sessionsSpot], tags: [TimelineName(text: Timeline.sessionTag)]), at: clock.time) ?? []
    }

    func testAKeptVisitIsAnEntryOfTheTimelineThatNamesThePlaceItOpens() async throws {
        try await visit("other")

        XCTAssertTrue(model.handleKey(earlier))
        try await wait("the visit entry") { self.visits.count == 1 }
        let entry = try XCTUnwrap(visits.first)
        XCTAssertEqual(entry.session?.flow.pages.map(\.spot), ["other"])
        XCTAssertEqual(entry.title, "Other")
        XCTAssertTrue(entry.block.contains("session=\(entry.id)\nsession.spot=other\nsession.steps=1"))
    }

    func testARepeatVisitMovesItsEntryToTheTopAndAQuickLookWritesNone() async throws {
        try await visit("other")
        try await visit("parts", for: 0.5)
        try await visit("other")

        XCTAssertTrue(model.handleKey(earlier))
        try await wait("the visit entries") { self.visits.count == 1 && self.model.window.stops.count == 1 }
        XCTAssertEqual(visits.map { $0.session?.flow.current?.spot }, ["other"])
    }

    func testCommandYOnACardThatBindsAHistoryOpensThatSpotWithItsTitleInTheMenu() async throws {
        try script("copies", toml: "title = 'Copies'\n\n\(TestSpot.sheet)", "printf 'item=c\\ntitle=C\\n'")
        try script("clips", toml: "title = 'Clips'\n\n[bindings]\nhistory = { spot = 'copies' }", "printf 'item=k\\ntitle=K\\n'")
        await model.reload()
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "clips" })

        XCTAssertEqual(model.extras(on: try XCTUnwrap(model.target)).first { $0.kind == .history }?.title, "Copies")
        XCTAssertTrue(model.handleKey(ActionKey(name: "y", isCommand: true)))

        try await wait("the history of clips") { self.model.flow.current?.spot == "copies" && self.model.searchText.isEmpty }
    }

    func testCommandYOnACardOpensTheTimelineWithTheWordOfThatSpotTyped() async throws {
        let core = folder.appendingPathComponent("core", isDirectory: true)
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        try FileManager.default.createSymbolicLink(at: core.appendingPathComponent("openspot.spot"), withDestinationURL: repo.appendingPathComponent("core/openspot.spot"))
        await model.reload()
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "other" })

        XCTAssertTrue(model.handleKey(ActionKey(name: "y", isCommand: true)))

        try await wait("the timeline of other") { self.model.flow.current == FlowSheet(spot: SpotsModel.timelineSpot) && self.model.searchText == "spot:other " }
        XCTAssertNil(model.flow.current?.query)
    }

    func testShiftCommandYIsTheDefaultKeyOfTheTimeline() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let defaults = Config(text: try String(contentsOf: repo.appendingPathComponent("app/defaults.toml"), encoding: .utf8))

        XCTAssertEqual(SpotChoices().spot(openedBy: ActionKey(name: "y", isCommand: true, isShift: true), over: defaults.arrangement), SpotsModel.timelineSpot)
    }

    func testAnOpenersWordsAreTypedWhenTheSheetOpens() async throws {
        try script("kept", toml: "title = 'Kept'", "printf 'item=k\\ntitle=Kept\\n'")
        await model.reload()
        let api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        let work = try XCTUnwrap(api.work(for: CommandRequest(arguments: ["spot", "open", "kept", "--query", "is:session "], folder: folder.path), input: { "" }))
        let answer = await work()

        XCTAssertEqual(answer.code, 0, answer.errors)
        try await wait("the words of the opener") { self.model.flow.current == FlowSheet(spot: "kept") && self.model.searchText == "is:session " }
        XCTAssertNil(model.flow.current?.query)
    }

    func testSlashTimelineAndReturnOpensTheTimelineAndKeepsThePanel() async throws {
        let core = folder.appendingPathComponent("core", isDirectory: true)
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        try FileManager.default.createSymbolicLink(at: core.appendingPathComponent("openspot.spot"), withDestinationURL: repo.appendingPathComponent("core/openspot.spot"))
        model.runs.api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        await model.reload()

        model.query = "/timeline"
        XCTAssertTrue(model.handleSearchKey(ActionKey(name: "return")))

        try await wait("the timeline") { self.model.flow.current == FlowSheet(spot: SpotsModel.timelineSpot) && self.model.searchText.isEmpty }
        try await wait("the rows of the timeline") { self.model.runsByID[SpotsModel.timelineSpot]?.list.all.isEmpty == false }
        XCTAssertEqual(host.dismissals, 0)
        XCTAssertNotNil(model.openSheetID)
    }

    func testTimeOnThePanelAfterAQuickLookDoesNotKeepIt() async throws {
        try await visit("other", for: 0.5)
        clock.advance(by: 3)

        XCTAssertFalse(model.handleKey(earlier))
        XCTAssertNil(model.openSheetID)
    }

    func testARunOnThePanelAfterAQuickLookDoesNotKeepTheLook() async throws {
        try await visit("other", for: 0.5)
        model.noteRun()

        XCTAssertFalse(model.handleKey(earlier))
        XCTAssertNil(model.openSheetID)
    }

    func testTheFirstCommandBracketOnThePanelSkipsThePlaceItShows() async throws {
        model.search("calc")
        model.noteRun()

        XCTAssertFalse(model.handleKey(earlier))
        XCTAssertEqual(model.searchText, "calc")
    }

    private func keptSession(of spot: String, route: String? = nil) throws -> String {
        var flow = Flow()
        flow.push(FlowSheet(spot: spot))
        if let route { flow.push(FlowSheet(spot: spot, route: route)) }
        var draft = Timeline.Draft(kind: .text, values: [spot], title: spot)
        draft.session = SessionPlace(flow: flow, query: "")
        return try XCTUnwrap(try model.runs.timeline.add(draft, of: SpotsModel.sessionsSpot, at: clock.time)).id
    }

    func testARowOfASessionOpensItsPlaceOnPressWithNoRunAndKeepsThePanelOpen() async throws {
        let id = try keptSession(of: "parts")
        model.pushFirst("other", moving: true)
        try await wait("the open other") { self.model.openSheetID == "other" }

        model.pick(SpotItem(title: "Parts", run: id, move: .session(id)), of: try XCTUnwrap(model.openEntry))

        try await wait("the session") { self.model.openSheetID == "parts" && self.model.transition.phase == .open }
        XCTAssertEqual(host.dismissals, 0)
        XCTAssertEqual(model.flow.pages.map(\.spot), ["parts"])
    }

    func testTheCommandOpensASessionWithItsPagesAndFailsOnAnUnknownOne() async throws {
        let id = try keptSession(of: "other", route: "o")
        try script("other", toml: "title = 'Other'", "printf 'item=o\\ntitle=Other\\n'")
        await model.reload()

        let opened = await ModelApp(model: model).openSession(id)
        let missing = await ModelApp(model: model).openSession("nope")

        XCTAssertTrue(opened)
        XCTAssertFalse(missing)
        try await wait("the session's page") { self.model.flow.current == FlowSheet(spot: "other", route: "o") }
        XCTAssertEqual(model.flow.pages.count, 2)
    }

    private func keep(_ spots: [String]) throws {
        for (index, spot) in spots.enumerated() {
            var flow = Flow()
            flow.push(FlowSheet(spot: spot))
            var draft = Timeline.Draft(kind: .text, values: [spot], title: spot, key: "\(index)")
            draft.session = SessionPlace(flow: flow, query: "")
            _ = try model.runs.timeline.add(draft, of: SpotsModel.sessionsSpot, at: clock.time.addingTimeInterval(Double(index)))
        }
    }

    func testCommandBracketWalksPastTheWindowAsItsReadsLandAndKeepsAtMostAWindowWhenTheWalkEnds() async throws {
        try keep(["other", "parts", "other", "parts", "other", "parts", "other", "parts"])
        model.readSessions(older: false)
        try await waitForSessions()
        XCTAssertEqual(model.window.stops.count, SessionWindow.size)

        let order = ["parts", "other", "parts", "other", "parts", "other", "parts", "other"]
        for (step, spot) in order.enumerated() {
            XCTAssertTrue(model.handleKey(earlier))
            try await wait("session \(step)") { self.model.openSheetID == spot && self.model.transition.phase == .open && self.model.window.index == step }
        }
        try await waitForSessions()
        XCTAssertTrue(model.window.isWhole)
        XCTAssertTrue(model.handleKey(earlier))
        XCTAssertEqual(model.window.index, 7)

        model.window.stopWalking()
        XCTAssertEqual(model.window.stops.count, SessionWindow.size)
    }

    func testANewModelOnTheSameTimelineReachesTheSessionsOfTheLastRun() async throws {
        try keep(["parts"])
        let files = model.files
        model.quit()
        model = SpotsModel(host: host, files: files, runs: SpotRuns(opening: SheetOpening(motionLength: motionLength), clock: clock.value, stopPause: stopPause, timeline: files.timeline))
        host.model = model
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        try await waitForSessions()

        try await walk(earlier, to: "parts")
    }

    func testPressesPastTheWindowWaitForOneReadAndLeaveNoBackForALaterRead() async throws {
        try keep(["other", "parts", "other", "parts", "other", "parts", "other", "parts"])
        model.readSessions(older: false)
        try await waitForSessions()

        for _ in 0..<8 { XCTAssertTrue(model.handleKey(earlier)) }
        try await waitForSessions()
        XCTAssertEqual(model.window.index, 5)

        model.window.stopWalking()
        model.readSessions(older: false)
        try await waitForSessions()
        XCTAssertNil(model.window.index)
    }

    func testATextSessionOnThePanelIsKeptInTheTimelineAndComesBackAfterAShow() async throws {
        model.search("2+2")
        model.noteRun()
        try await visit("other")
        try await wait("the sessions on disk") { self.visits.count == 2 }
        model.panelWillHide()
        model.panelDidHide()
        model.isShown = true
        model.panelWillShow()
        try await waitForSessions()

        XCTAssertTrue(model.handleKey(earlier))
        try await wait("other") { self.model.openSheetID == "other" }
        XCTAssertTrue(model.handleKey(earlier))

        try await wait("the text session") { self.model.openSheetID == nil && self.model.searchText == "2+2" }
    }

    func testCommandBracketMovesOnlyThroughThePagesOfASessionAndNeverIntoAnother() async throws {
        try await visit("other")

        XCTAssertFalse(model.handleKey(back))
        XCTAssertNil(model.openSheetID)
        model.pushFirst("parts", moving: true)
        try await wait("the open parts") { self.model.openSheetID == "parts" && self.model.transition.phase == .open }
        XCTAssertTrue(model.handleKey(back))

        XCTAssertEqual(model.openSheetID, "parts")
        XCTAssertNil(model.window.index)
    }
}
