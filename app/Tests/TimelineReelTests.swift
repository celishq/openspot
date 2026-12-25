import XCTest
@testable import OpenspotCore

@MainActor
final class TimelineReelTests: PanelCase {
    private var clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    override func setUp() async throws {
        try await super.setUp()
        let afternoon = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 86_400 * 400)).addingTimeInterval(15 * 3600)
        clock.advance(by: afternoon.timeIntervalSince(clock.time))
    }

    private func add(_ value: String, app: String?, hoursAgo: Double, picture: Bool = false, spot: String = "clipboard-history") throws {
        var draft = Timeline.Draft(kind: .text, values: [value], app: app)
        draft.icon = app.map { "/Applications/\($0).app" }
        if picture { draft.picture = Data("PNG".utf8) }
        _ = try model.runs.timeline.add(draft, of: spot, at: clock.time.addingTimeInterval(-hoursAgo * 3600))
    }

    private func reel() -> TimelineReel {
        TimelineReel(runs: model.runs, allows: { [host] reason in await host.allows(reason) })
    }

    func testTheReelListsTheWeekByDayNewestFirstAndStacksTheOlderCopiesBehind() throws {
        try add("old", app: "Safari", hoursAgo: 24 * 8)
        try add("yesterday", app: "Safari", hoursAgo: 24)
        try add("from Xcode", app: "Xcode", hoursAgo: 2.5, picture: true)
        try add("from Mail", app: "Mail", hoursAgo: 2)
        try add("again Xcode", app: "Xcode", hoursAgo: 1.5)
        try add("from Safari", app: "Safari", hoursAgo: 0.5)
        let reel = reel()

        reel.read()

        XCTAssertEqual(reel.records.map(\.text), ["from Safari", "again Xcode", "from Mail", "from Xcode", "yesterday"])
        XCTAssertEqual(reel.records.first?.icon, "/Applications/Safari.app")
        XCTAssertEqual(reel.sections.map(\.title), ["Today", "Yesterday"])
        XCTAssertEqual(reel.sections.first?.records.map(\.text), ["from Safari", "again Xcode", "from Mail", "from Xcode"])
        XCTAssertEqual(reel.behind.map(\.text), ["again Xcode", "from Mail", "from Xcode", "yesterday"])

        reel.step(by: 3)
        XCTAssertEqual(reel.behind.map(\.text), ["yesterday"])
    }

    func testARecordSaysWhenItIsDeleted() throws {
        var short = Timeline.Draft(kind: .text, values: ["sk_" + "live_4eC39HqLyjWDarjtT1zdp7dc"], app: "Terminal")
        short.keep = 600
        let kept = try XCTUnwrap(try model.runs.timeline.add(short, of: "clipboard-history", at: clock.time.addingTimeInterval(-60)))
        try add("sk_" + "live_9zK39HqLyjWDarjtT1zdp7dc", app: "Terminal", hoursAgo: 0.5)
        let reel = reel()

        reel.read()

        XCTAssertEqual(reel.records.map(\.kind), [.secret, .secret])
        XCTAssertEqual(reel.records.map(\.until), [kept.at.addingTimeInterval(600), clock.time.addingTimeInterval(1800)])
    }

    func testASpotFilterKeepsOnlyItsRecords() throws {
        try add("copied", app: "Safari", hoursAgo: 2)
        try add("Call the bank", app: nil, hoursAgo: 1, spot: "reminders")
        let reel = reel()
        reel.read()

        XCTAssertEqual(reel.spots, ["clipboard-history", "reminders"])
        reel.show(spot: "reminders")

        XCTAssertEqual(reel.records.map(\.text), ["Call the bank"])
        XCTAssertEqual(reel.spot, "reminders")
        reel.show(spot: nil)
        XCTAssertEqual(reel.records.count, 2)
    }

    func testArrowsStepThroughTime() throws {
        try add("a", app: "Safari", hoursAgo: 100)
        try add("b", app: "Xcode", hoursAgo: 50)
        try add("c", app: "Safari", hoursAgo: 1)
        let reel = reel()
        reel.read()

        reel.step(by: 1)
        XCTAssertEqual(reel.selected?.text, "b")
        reel.step(by: 5)
        XCTAssertEqual(reel.selected?.text, "a")
        reel.step(by: -1)
        XCTAssertEqual(reel.selected?.text, "b")
    }

    func testACopiedImageOrFileCarriesItsFiles() throws {
        let image = try temporaryFolder().appendingPathComponent("shot.png")
        try Data("PNG".utf8).write(to: image)
        _ = try model.runs.timeline.add(Timeline.Draft(kind: .file, values: [image.path], app: "Finder"), of: "clipboard-history", at: clock.time.addingTimeInterval(-60))
        let reel = reel()

        reel.read()

        XCTAssertEqual(reel.selected?.kind, .image(URL(fileURLWithPath: try XCTUnwrap(reel.selected?.files.first?.path))))
        XCTAssertEqual(reel.selected?.files.map(\.lastPathComponent), ["shot.png"])
        XCTAssertEqual(reel.selected?.text, "shot.png")
    }

    private func addFile(_ name: String, hoursAgo: Double) throws -> URL {
        let file = try temporaryFolder().appendingPathComponent(name)
        try Data("PNG".utf8).write(to: file)
        let entry = try model.runs.timeline.add(Timeline.Draft(kind: .file, values: [file.path], app: "Finder"), of: "clipboard-history", at: clock.time.addingTimeInterval(-hoursAgo * 3600))
        return URL(fileURLWithPath: try XCTUnwrap(entry?.files.first?.path))
    }

    func testCopyPutsTheFilesOfEachChosenEntryOnTheClipboard() throws {
        let files = try [addFile("shot.png", hoursAgo: 1), addFile("notes.zip", hoursAgo: 2)]
        let board = FakeClipboard(text: "before")
        let reel = reel()
        reel.read()

        XCTAssertEqual(try reel.copy(to: board), 1)
        XCTAssertEqual(board.files(), [files[0]])

        reel.select(Set(reel.records.map(\.id)))
        XCTAssertEqual(try reel.copy(to: board), 2)
        XCTAssertEqual(board.files(), files)
    }

    func testCopyOfTextWithAFileWritesThePathOfTheFile() throws {
        try add("words", app: "Notes", hoursAgo: 1)
        let file = try addFile("shot.png", hoursAgo: 2)
        let board = FakeClipboard()
        let reel = reel()
        reel.read()
        reel.select(Set(reel.records.map(\.id)))

        XCTAssertEqual(try reel.copy(to: board), 2)
        XCTAssertEqual(board.text(), "words\n" + file.path)
    }

    func testTheReelFollowsANewCopyAsItComes() throws {
        try add("first", app: "Safari", hoursAgo: 1)
        let reel = reel()
        reel.read()

        try add("second", app: "Mail", hoursAgo: 0.1)
        model.runs.timelineChanged("clipboard-history", by: "clipboard-history")

        XCTAssertEqual(reel.records.map(\.text), ["second", "first"])
    }

    func testARecordNamesItsAppByTheAppNotItsBundleID() throws {
        var draft = Timeline.Draft(kind: .text, values: ["hi"], app: "com.superlogical.rex")
        draft.icon = "/Applications/Rex.app"
        _ = try model.runs.timeline.add(draft, of: "clipboard-history", at: clock.time.addingTimeInterval(-60))
        let reel = reel()

        reel.read()

        XCTAssertEqual(reel.selected?.app, "Rex")
    }

    func testSeveralChosenCopiesKeepTheListOrderAndDeleteTogether() throws {
        try add("a", app: "Safari", hoursAgo: 3)
        try add("b", app: "Mail", hoursAgo: 2)
        try add("c", app: "Notes", hoursAgo: 1)
        let reel = reel()
        reel.read()
        let ids = Dictionary(uniqueKeysWithValues: reel.records.map { ($0.text, $0.id) })

        reel.select(Set([ids["a"]!, ids["c"]!]))
        XCTAssertEqual(reel.chosen.map(\.text), ["c", "a"])

        let gone = Set(reel.chosen.map(\.id))
        reel.delete(gone)
        XCTAssertEqual(reel.records.map(\.text), ["b"])
        XCTAssertEqual(reel.chosen.map(\.text), ["b"])

        reel.restore(gone)
        XCTAssertEqual(reel.records.map(\.text), ["c", "b", "a"])
    }

    func testATypedWordKeepsOnlyTheRecordsThatHoldIt() throws {
        try add("Rua Augusta 24", app: "Mail", hoursAgo: 3)
        try add("sk_" + "live_4eC39HqLyjWDarjtT1zdp7dc", app: "Terminal", hoursAgo: 0.5)
        try add("other", app: "Notes", hoursAgo: 0.25)
        let reel = reel()
        reel.read()

        XCTAssertEqual(reel.records.first { $0.app == "Terminal" }?.text.contains("4eC39"), false)
        reel.search("augusta")

        XCTAssertEqual(reel.records.map(\.text), ["Rua Augusta 24"])
        XCTAssertEqual(reel.selected?.text, "Rua Augusta 24")
    }

    func testALockedTimelineShowsNothingUntilTouchIDPasses() async throws {
        try add("hidden", app: "Notes", hoursAgo: 1)
        model.runs.timeline.lock()
        let reel = reel()

        reel.read()
        XCTAssertTrue(reel.isLocked)
        XCTAssertEqual(reel.records, [])
        host.allowsActs = true
        await reel.unlock()

        XCTAssertFalse(reel.isLocked)
        XCTAssertEqual(reel.records.map(\.text), ["hidden"])
        XCTAssertEqual(host.asked, ["unlock your Timeline"])

        reel.lock()
        XCTAssertTrue(reel.isLocked)
        XCTAssertEqual(reel.records, [])
    }

    func testALockedTimelineOpenedForOneSpotKeepsThatSpotAfterTouchID() async throws {
        try add("mine", app: "Notes", hoursAgo: 1, spot: "notes")
        try add("other", app: "Notes", hoursAgo: 2)
        model.runs.timeline.explained(at: clock.time)
        model.runs.timeline.lock()
        host.allowsActs = true
        let reel = reel()

        reel.show(spot: "notes")
        await reel.open()

        XCTAssertEqual(reel.spot, "notes")
        XCTAssertEqual(reel.records.map(\.text), ["mine"])
    }

    func testASpotsFailureIsListedAndMarkedAsOne() async throws {
        try add("copied", app: "Notes", hoursAgo: 2)
        let draft = Timeline.Draft(kind: .text, values: ["exit 1: no token"], title: "Weather failed", icon: "exclamationmark.triangle.fill", tags: [Timeline.failureTag])
        _ = try model.runs.timeline.add(draft, of: "weather", at: clock.time.addingTimeInterval(-3600))
        let reel = reel()

        reel.read()

        XCTAssertEqual(reel.records.map(\.kind), [.failure, .text])
        XCTAssertEqual(reel.records.first?.text, "Weather failed\nexit 1: no token")
        XCTAssertNil(reel.records.first?.icon)
    }

    func testOpeningAnUnlockedTimelineAsksNothing() async throws {
        try add("seen", app: "Notes", hoursAgo: 1)
        let reel = reel()

        await reel.open()

        XCTAssertEqual(host.asked, [])
        XCTAssertEqual(reel.records.map(\.text), ["seen"])
    }

    func testShiftArrowsExtendTheChoiceFromWhereItStartedAndAnArrowEndsIt() throws {
        for (index, word) in ["one", "two", "three", "four"].enumerated() { try add(word, app: "Notes", hoursAgo: Double(index + 1)) }
        let reel = reel()
        reel.read()

        reel.extend(by: 1)
        reel.extend(by: 1)
        XCTAssertEqual(reel.chosen.map(\.text), ["one", "two", "three"])
        XCTAssertEqual(reel.focus, reel.records[2].id)

        reel.extend(by: -1)
        XCTAssertEqual(reel.chosen.map(\.text), ["one", "two"])

        reel.step(by: 1)
        XCTAssertEqual(reel.chosen.map(\.text), ["three"])
        XCTAssertEqual(reel.focus, reel.records[2].id)

        reel.extend(by: -1)
        XCTAssertEqual(reel.chosen.map(\.text), ["two", "three"])
    }

    func testTheFirstOpenExplainsTheTimelineBeforeItAsksForTouchIDAndNeverAgain() async throws {
        try add("hidden", app: "Notes", hoursAgo: 1)
        model.runs.timeline.lock()
        host.allowsActs = true
        let first = reel()

        await first.open()
        XCTAssertTrue(first.explains)
        XCTAssertEqual(host.asked, [])

        await first.endExplaining()
        XCTAssertFalse(first.explains)
        XCTAssertEqual(host.asked, ["unlock your Timeline"])

        model.runs.timeline.lock()
        let next = reel()
        await next.open()
        XCTAssertFalse(next.explains)
        XCTAssertEqual(host.asked, ["unlock your Timeline", "unlock your Timeline"])
    }

    func testTheReelNamesEachSpotOnceFromItsManifestOrItsID() throws {
        try add("copy", app: "Notes", hoursAgo: 1)
        try add("mood", app: nil, hoursAgo: 2, spot: "good-moods")
        let reel = reel()

        reel.read()

        XCTAssertEqual(reel.looks["good-moods"]?.name, "Good Moods")
        XCTAssertEqual(Set(reel.looks.keys), ["clipboard-history", "good-moods"])
    }
}
