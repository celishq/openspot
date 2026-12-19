import XCTest
@testable import OpenspotCore

@MainActor
final class TimelineTests: PanelCase {
    private var clock = FakeClock()

    private var store: URL {
        folder.appendingPathComponent("config/timeline", isDirectory: true)
    }

    override var runClock: RunClock {
        clock.value
    }

    override func setUp() async throws {
        try await super.setUp()
        takeCalls()
        try script("notes", toml: "title = 'Notes'\nuses = { timeline = '' }", "printf 'item=a\\ntitle=A\\n'")
        try script("other", toml: "title = 'Other'\nuses = { timeline = '' }", "printf 'item=o\\ntitle=O\\n'")
        try script("reader", toml: "title = 'Reader'\nuses = { timeline = '', spots = '' }", """
        printf 'show\\n' >> '\(folder.appendingPathComponent("shows").path)'
        printf 'item=r\\ntitle=R\\n'
        """)
        await model.reload()
    }

    private func call(_ words: [String], of id: String = "notes", input: String = "") async throws -> CommandAnswer {
        let api = try XCTUnwrap(model.runs.api)
        let caller = SpotCaller(spot: try XCTUnwrap(model.runsByID[id]?.spot))
        let work = try XCTUnwrap(api.work(for: CommandRequest(arguments: ["timeline"] + words, folder: folder.path, caller: caller), stdin: DataStream(input)))
        return await work()
    }

    private func listed(_ words: [String] = [], of id: String = "notes") async throws -> [TextBlock] {
        let answer = try await call(["list"] + words, of: id)
        XCTAssertEqual(answer.code, 0, answer.errors)
        return TextBlock.blocks(in: answer.output)
    }

    private func add(_ words: [String], of id: String = "notes") async throws -> String {
        let answer = try await call(["add"] + words, of: id)
        XCTAssertEqual(answer.code, 0, answer.errors)
        return answer.output.trimmingCharacters(in: .newlines)
    }

    func testAnAddedEntryListsNewestFirstWithItsTitleSpotAndValue() async throws {
        _ = try await add(["text=first line\nsecond", "app=com.apple.Notes"])
        clock.advance(by: 5)
        let id = try await add(["url=https://a.com", "title=A page", "detail=Pull request #12"])

        let blocks = try await listed()

        XCTAssertEqual(blocks.map { $0.value("title") }, ["A page", "first line"])
        XCTAssertEqual(blocks.first?.value("item"), id)
        XCTAssertEqual(blocks.first?.value("url"), "https://a.com")
        XCTAssertEqual(blocks.map { $0.value("kind") }, ["url", "text"])
        XCTAssertEqual(blocks.map { $0.value("type") }, ["link", "text"])
        XCTAssertEqual(blocks.first?.value("detail"), "Pull request #12")
        XCTAssertNil(blocks.last?.value("detail"))
        XCTAssertEqual(blocks.last?.value("text"), "first line\nsecond")
        XCTAssertEqual(blocks.last?.value("app"), "com.apple.Notes")
        XCTAssertEqual(blocks.last?.value("spot"), "notes")
    }

    func testTheLinesOnStdinAddAnEntryAndNoValueAddsNone() async throws {
        let empty = try await call(["add"], input: "title=Nothing\n")
        XCTAssertEqual(empty.code, 0, empty.errors)
        XCTAssertEqual(empty.output, "")

        let added = try await call(["add"], input: "text=hello\ntitle=Greeting\n")
        XCTAssertEqual(added.code, 0, added.errors)

        let blocks = try await listed()
        XCTAssertEqual(blocks.map { $0.value("title") }, ["Greeting"])
    }

    func testTwoKindsOrAnUnknownKeyFail() async throws {
        let two = try await call(["add", "text=a", "url=https://a.com"])
        let unknown = try await call(["add", "colour=red"])

        XCTAssertEqual(two.code, 2)
        XCTAssertEqual(unknown.code, 2)
        XCTAssertTrue(unknown.errors.contains("colour=red"), unknown.errors)
    }

    func testAboutKeepsTheEntriesOfOneSpotAndUnderIsSessionTheVisitsThatOpenIt() async throws {
        _ = try await add(["text=note"])
        _ = try await add(["text=elsewhere"], of: "other")
        var visit = Timeline.Draft(kind: .text, values: ["Notes"], title: "Notes")
        var flow = Flow()
        flow.push(FlowSheet(spot: "notes"))
        visit.session = SessionPlace(flow: flow, query: "")
        _ = try model.runs.timeline.add(visit, of: SpotsModel.sessionsSpot, at: clock.time.addingTimeInterval(1))

        let entries = try await listed(["--all", "--about", "notes"], of: "reader")
        let visits = try await listed(["--all", "--about", "notes", "--search", "is:session"], of: "reader")

        XCTAssertEqual(entries.map { $0.value("title") }, ["note"])
        XCTAssertEqual(visits.map { $0.value("title") }, ["Notes"])
        XCTAssertEqual(visits.first?.value("session.spot"), "notes")
    }

    func testAnEntryOfTheSameKeyMovesTheOldOneToTheTop() async throws {
        _ = try await add(["text=a", "key=k"])
        clock.advance(by: 1)
        _ = try await add(["text=b"])
        clock.advance(by: 1)
        _ = try await add(["text=a again", "key=k"])

        let blocks = try await listed()

        XCTAssertEqual(blocks.map { $0.value("text") }, ["a again", "b"])
    }

    func testAnEntryOfTheSameKeyWithNoAppKeepsTheAppIconAndTagsOfTheOldOne() async throws {
        let old = try await add(["text=a", "key=k", "app=com.apple.Safari", "icon=/Applications/Safari.app"])
        _ = try await call(["tag", old, "pinned"])
        clock.advance(by: 1)
        _ = try await add(["text=a", "key=k"])

        let blocks = try await listed()

        XCTAssertEqual(blocks.map { $0.value("app") }, ["com.apple.Safari"])
        XCTAssertEqual(blocks.first?.value("icon"), "/Applications/Safari.app")
        XCTAssertEqual(blocks.first?.values("tag"), ["pinned"])
    }

    func testAListedEntrySaysWhatItHoldsAndTheIconToShow() async throws {
        _ = try await add(["text=first\nsecond\nthird"])
        _ = try await add(["text=hello", "icon=/Applications/Safari.app"])
        _ = try await add(["text=#FF3B30"])
        _ = try await add(["url=https://github.com/a/b?c=1"])
        _ = try await add(["file=/tmp/shot.png"])
        _ = try await add(["file=/tmp/a.txt", "file=/tmp/b.txt"])

        let blocks = try await listed(["--order", "oldest"])

        XCTAssertEqual(blocks.map { $0.value("what") }, ["3 lines", "5 characters", "7 characters", "github.com", "Image", "2 files"])
        XCTAssertEqual(blocks.map { $0.value("look") }, ["textformat", "/Applications/Safari.app", "#ff3b30", "link", "/tmp/shot.png", "doc"])
    }

    func testAForgottenEntryLeavesTheListAndARestoreBringsItBack() async throws {
        let id = try await add(["text=secret"])

        let forgot = try await call(["forget", id])
        XCTAssertEqual(forgot.code, 0, forgot.errors)
        let hidden = try await listed()
        XCTAssertEqual(hidden.count, 0)

        let restored = try await call(["restore", id])
        XCTAssertEqual(restored.code, 0, restored.errors)
        let shown = try await listed()
        XCTAssertEqual(shown.map { $0.value("text") }, ["secret"])
    }

    func testAnEntryForgottenLongAgoCannotBeRestored() async throws {
        let id = try await add(["text=secret"])
        _ = try await call(["forget", id])
        clock.advance(by: 11 * 60)
        _ = try await listed()

        let restored = try await call(["restore", id])

        XCTAssertEqual(restored.code, 1)
    }

    func testAForgottenEntryLeavesTheDiskTenMinutesLaterWithNoCall() async throws {
        let id = try await add(["text=secret"])
        _ = try await call(["forget", id])
        let day = try XCTUnwrap(FileManager.default.contentsOfDirectory(at: store.appendingPathComponent("notes"), includingPropertiesForKeys: nil).first { $0.pathExtension == "jsonl" })

        clock.advance(by: 11 * 60)

        try await wait("the forgotten entry leaves the disk", until: { !FileManager.default.fileExists(atPath: day.path) })
    }

    func testTheTimelineLetsGoOfItsEntriesAMinuteAfterItsLastCallAndReadsThemAgain() async throws {
        _ = try await add(["text=kept"])
        XCTAssertTrue(model.runs.timeline.holdsEntries)

        clock.advance(by: SpotRuns.timelineHold + 1)

        try await wait("the timeline lets go of its entries", until: { !self.model.runs.timeline.holdsEntries })
        let blocks = try await listed()
        XCTAssertEqual(blocks.map { $0.value("text") }, ["kept"])
    }

    func testAKeptFileOutlivesItsOriginal() async throws {
        let original = folder.appendingPathComponent("report.txt")
        try "the report".write(to: original, atomically: true, encoding: .utf8)
        _ = try await add(["file=\(original.path)"])
        try FileManager.default.removeItem(at: original)

        let blocks = try await listed()

        let kept = try XCTUnwrap(blocks.first?.value("file"))
        XCTAssertNotEqual(kept, original.path)
        XCTAssertEqual(try String(contentsOfFile: kept, encoding: .utf8), "the report")
        XCTAssertEqual(blocks.first?.value("title"), "report.txt")
    }

    func testAFileOverTheCloneLimitKeepsOnlyALink() async throws {
        let original = folder.appendingPathComponent("movie.mov")
        FileManager.default.createFile(atPath: original.path, contents: nil)
        let handle = try FileHandle(forWritingTo: original)
        try handle.truncate(atOffset: UInt64(Timeline.entryLimit + 1))
        try handle.close()

        _ = try await add(["file=\(original.path)"])

        let blocks = try await listed()
        XCTAssertEqual(blocks.first?.value("file"), original.path)
    }

    func testAFolderKeepsOnlyALink() async throws {
        let original = folder.appendingPathComponent("project", isDirectory: true)
        try FileManager.default.createDirectory(at: original, withIntermediateDirectories: true)

        _ = try await add(["file=\(original.path)"])

        let blocks = try await listed()
        XCTAssertEqual(blocks.first?.value("file"), original.path)
        let kept = try FileManager.default.contentsOfDirectory(atPath: store.appendingPathComponent("notes").path)
        XCTAssertEqual(kept.filter { !$0.hasSuffix(".jsonl") }, [])
    }

    func testAKeyedAddThatFailsKeepsTheOldEntry() async throws {
        _ = try await add(["text=a", "key=k"])

        let bad = try await call(["add", "text=", "key=k"])

        XCTAssertEqual(bad.code, 2)
        let blocks = try await listed()
        XCTAssertEqual(blocks.map { $0.value("text") }, ["a"])
    }

    func testAnEntryOlderThanTheKeptDaysIsDroppedWithItsDay() async throws {
        let old = ISO8601DateFormatter().string(from: clock.time.addingTimeInterval(-40 * 86_400))
        _ = try await add(["text=old", "at=\(old)"])
        _ = try await add(["text=new"])

        let blocks = try await listed()

        XCTAssertEqual(blocks.map { $0.value("text") }, ["new"])
        let days = try FileManager.default.contentsOfDirectory(atPath: store.appendingPathComponent("notes").path).filter { $0.hasSuffix(".jsonl") }
        XCTAssertEqual(days.count, 1)
    }

    func testAnEntryWithItsOwnKeepIsDroppedWhenItEnds() async throws {
        _ = try await add(["text=brief", "keep=1h"])
        clock.advance(by: 1)
        _ = try await add(["text=long", "keep=7d"])
        clock.advance(by: 1)
        _ = try await add(["text=plain"])
        clock.advance(by: 2 * 3_600)

        let blocks = try await listed()

        XCTAssertEqual(blocks.map { $0.value("text") }, ["plain", "long"])
    }

    func testAnEntryWithALongerKeepOutlivesThirtyDaysAndNoCallSetsASpanForAll() async throws {
        _ = try await add(["text=year", "keep=90d"])
        clock.advance(by: 1)
        _ = try await add(["text=plain"])
        let keep = try await call(["keep", "7"])
        clock.advance(by: 40 * 86_400)

        let blocks = try await listed()

        XCTAssertEqual(blocks.map { $0.value("text") }, ["year"])
        XCTAssertNotEqual(keep.code, 0)
    }

    func testASecretIsListedMaskedLeftOutOfSearchAndKeptAnHour() async throws {
        let key = "sk_" + "live_51HxQ2bL8xY0aBcDeFgHiJkLmNoP"
        let id = try await add(["text=\(key)"])
        clock.advance(by: 1)
        _ = try await add(["text=sk_live notes"])

        let all = try await listed()
        let found = try await listed(["--search", "sk_live"])
        let got = try await call(["get", id])
        clock.advance(by: 3_601)
        let later = try await listed()

        XCTAssertEqual(all.last?.value("text"), "sk_l••••••NoP")
        XCTAssertEqual(all.last?.value("title"), "sk_l••••••NoP")
        XCTAssertEqual(all.last?.value("secret"), "true")
        XCTAssertEqual(found.map { $0.value("text") }, ["sk_live notes"])
        XCTAssertEqual(got.output, key)
        XCTAssertEqual(later.map { $0.value("text") }, ["sk_live notes"])
    }

    private func asPerson(_ words: [String]) async throws -> CommandAnswer {
        let api = try XCTUnwrap(model.runs.api)
        let work = try XCTUnwrap(api.work(for: CommandRequest(arguments: ["timeline"] + words, folder: folder.path)))
        return await work()
    }

    func testADeleteSinceAnAgeRemovesTheNewerEntriesForGoodAndOnlyThePersonRunsIt() async throws {
        let old = try await add(["text=old"])
        clock.advance(by: 30 * 60)
        _ = try await add(["text=new"])
        _ = try await add(["text=theirs"], of: "other")
        clock.advance(by: 60)

        let refused = try await call(["delete", "15m"])
        let some = try await asPerson(["delete", "15m", "--spot", "other"])
        let rest = try await asPerson(["delete", "15m"])
        let wrong = try await asPerson(["delete", "soon"])

        XCTAssertNotEqual(refused.code, 0)
        XCTAssertEqual(some.output, "1\n", some.errors)
        XCTAssertEqual(rest.output, "1\n")
        XCTAssertEqual(wrong.code, 2)
        let all = try await listed(["--all"], of: "reader")
        XCTAssertEqual(all.map { $0.value("item") }, [old])
        let restored = try await call(["restore", old])
        XCTAssertNotEqual(restored.code, 0)
    }

    func testALockedTimelineReadsNothingUntilTouchIDPassesAndStillAdds() async throws {
        let id = try await add(["text=before"])

        let locked = try await call(["lock"])
        let refused = try await call(["list"])
        let hidden = try await call(["get", id])
        clock.advance(by: 1)
        let added = try await call(["add", "text=while locked"])
        host.allowsActs = false
        let failed = try await asPerson(["unlock"])
        host.allowsActs = true
        let unlocked = try await asPerson(["unlock"])
        let open = try await listed()

        XCTAssertEqual(locked.code, 0, locked.errors)
        XCTAssertEqual(refused.code, 3)
        XCTAssertTrue(refused.errors.contains("locked"), refused.errors)
        XCTAssertEqual(hidden.code, 3)
        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertNotEqual(failed.code, 0)
        XCTAssertEqual(unlocked.code, 0, unlocked.errors)
        XCTAssertEqual(host.asked, ["unlock your Timeline", "unlock your Timeline"])
        XCTAssertEqual(open.map { $0.value("text") }, ["while locked", "before"])
    }

    func testATimelineThatLocksAfterAWhileStartsLockedAndLocksAgainAfterItsQuietTime() throws {
        let timeline = Timeline(folder: store, lockAfter: 900)
        let now = Date()

        XCTAssertTrue(timeline.isLocked(at: now))
        timeline.unlock(at: now)
        XCTAssertFalse(timeline.isLocked(at: now.addingTimeInterval(600)))
        timeline.used(at: now.addingTimeInterval(600))
        XCTAssertFalse(timeline.isLocked(at: now.addingTimeInterval(1_400)))
        XCTAssertTrue(timeline.isLocked(at: now.addingTimeInterval(1_501)))
    }

    func testAPictureKeptWithAnEntryPrintsBackAndOnlyItsSpotAddsOne() async throws {
        let shot = folder.appendingPathComponent("shot.png")
        try Data("PNG window".utf8).write(to: shot)
        let id = try await add(["text=copied", "picture=\(shot.path)"])
        try FileManager.default.removeItem(at: shot)
        clock.advance(by: 1)
        let bare = try await add(["text=bare"])

        let listed = try await listed()
        let printed = try await call(["picture", id, "-"])
        let added = try await call(["picture", bare, "--add"], input: "PNG screen")
        let other = try await call(["picture", bare, "--add"], of: "other", input: "PNG theirs")
        let second = try await call(["picture", bare, "-"])
        let none = try await call(["picture", "nope", "-"])

        XCTAssertEqual(listed.map { $0.value("picture") }, [nil, "true"])
        XCTAssertEqual(printed.output, "PNG window")
        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertNotEqual(other.code, 0)
        XCTAssertEqual(second.output, "PNG screen")
        XCTAssertNotEqual(none.code, 0)
    }

    func testTheAppDrawsThePictureOfAnEntryOnlyWhileTheTimelineIsOpen() async throws {
        let shot = folder.appendingPathComponent("shot.png")
        try Data("PNG window".utf8).write(to: shot)
        let id = try await add(["text=copied", "picture=\(shot.path)"])
        let pictures = model.runs.timelinePictures

        let open = pictures(id)
        _ = try await call(["lock"])
        let locked = pictures(id)

        XCTAssertEqual(open, Data("PNG window".utf8))
        XCTAssertNil(locked)
        XCTAssertNil(pictures("nope"))
    }

    func testOpenOpensTheTimelineWindowAndTakesNoWord() async throws {
        let opened = try await call(["open"])
        let extra = try await call(["open", "now"])

        XCTAssertEqual(opened.code, 0, opened.errors)
        XCTAssertNotEqual(extra.code, 0)
        XCTAssertEqual(host.timelineOpens, 1)
    }

    func testAKeepThatIsNoSpanIsRefused() async throws {
        let answer = try await call(["add", "text=a", "keep=soon"], of: "notes")

        XCTAssertEqual(answer.code, 2)
        XCTAssertTrue(answer.errors.contains("keep="), answer.errors)
    }

    func testTagAddsATagThatUntagTakesAwayAndATaggedEntryEndsWithTheKeptDays() async throws {
        let kept = try await add(["text=kept"])
        let other = try await add(["text=other"])

        let tagged = try await call(["tag", kept, "pinned"])
        _ = try await call(["tag", other, "work"])
        _ = try await call(["untag", other, "work"])
        let session = try await call(["tag", kept, "session"])
        let blocks = try await listed()
        clock.advance(by: 31 * 86_400)
        let later = try await listed()

        XCTAssertEqual(tagged.code, 0, tagged.errors)
        XCTAssertEqual(blocks.map { $0.values("tag") }.sorted { $0.count < $1.count }, [[], ["pinned"]])
        XCTAssertEqual(later.map { $0.value("text") }, [])
        XCTAssertEqual(session.code, 2)
    }

    func testAWriteOfAPausedTimeStaysOutWhenThePauseEndsBeforeTheWriteRuns() async throws {
        let timeline = Timeline(folder: store)
        let now = Date()
        for n in 0..<50 { timeline.add(Timeline.Draft(kind: .text, values: ["busy \(n)"]), of: "notes", at: now) { _ in } }
        timeline.pause(until: now.addingTimeInterval(3600), at: now)
        timeline.add(Timeline.Draft(kind: .text, values: ["paused"]), of: "notes", at: now) { _ in }
        timeline.pause(until: nil, at: now)
        let written = expectation(description: "the write after the pause")
        timeline.add(Timeline.Draft(kind: .text, values: ["after"]), of: "notes", at: now) { _ in written.fulfill() }
        await fulfillment(of: [written], timeout: 30)

        let values = timeline.list(Timeline.Query(), at: now)?.map(\.value) ?? []

        XCTAssertFalse(values.contains("paused"))
        XCTAssertTrue(values.contains("after"))
    }

    func testTheByteLimitDropsTheOldestEntries() throws {
        let timeline = Timeline(folder: store, byteLimit: 10)
        let now = Date()
        _ = try timeline.add(Timeline.Draft(kind: .text, values: ["12345678"]), of: "notes", at: now)
        _ = try timeline.add(Timeline.Draft(kind: .text, values: ["abcdefgh"]), of: "notes", at: now.addingTimeInterval(1))

        let entries = timeline.list(Timeline.Query(), at: now.addingTimeInterval(2)) ?? []

        XCTAssertEqual(entries.map(\.value), ["abcdefgh"])
    }

    func testTheTextQueryRanksATitleMatchOverANewerValueMatchAsThePanelDoes() throws {
        let timeline = Timeline(folder: store)
        let now = Date()
        _ = try timeline.add(Timeline.Draft(kind: .text, values: ["agenda"], title: "Meeting Notes"), of: "notes", at: now)
        _ = try timeline.add(Timeline.Draft(kind: .text, values: ["the meeting moved"], title: "Mail"), of: "notes", at: now.addingTimeInterval(1))

        let found = timeline.list(Timeline.Query(text: "meeting"), at: now.addingTimeInterval(2)) ?? []
        let reversed = timeline.list(Timeline.Query(text: "notes meeting"), at: now.addingTimeInterval(2)) ?? []

        XCTAssertEqual(found.map(\.title), ["Meeting Notes", "Mail"])
        XCTAssertEqual(reversed.map(\.title), ["Meeting Notes"])
    }

    func testTheTextQueryRanksTheMatchesInsideEachDayAndKeepsTheDaysNewestFirst() throws {
        let timeline = Timeline(folder: store)
        let now = Date()
        _ = try timeline.add(Timeline.Draft(kind: .text, values: ["agenda"], title: "Meeting Notes"), of: "notes", at: now.addingTimeInterval(-2 * 86_400))
        _ = try timeline.add(Timeline.Draft(kind: .text, values: ["the meeting moved"], title: "Mail"), of: "notes", at: now.addingTimeInterval(-1))
        _ = try timeline.add(Timeline.Draft(kind: .text, values: ["lunch"], title: "Meeting"), of: "notes", at: now.addingTimeInterval(-2))

        let found = timeline.list(Timeline.Query(text: "meeting"), at: now) ?? []

        XCTAssertEqual(found.map(\.title), ["Meeting", "Mail", "Meeting Notes"])
    }

    func testAnOrderListsByTimeAlsoWithASearch() async throws {
        for word in ["tea one", "coffee", "tea two"] {
            _ = try await add(["text=\(word)"])
            clock.advance(by: 1)
        }

        let oldest = try await listed(["--order", "oldest"])
        let searched = try await listed(["--search", "tea", "--order", "oldest"])
        let newest = try await listed(["--search", "tea", "--order", "newest"])
        let wrong = try await call(["list", "--order", "best"])

        XCTAssertEqual(oldest.map { $0.value("text") }, ["tea one", "coffee", "tea two"])
        XCTAssertEqual(searched.map { $0.value("text") }, ["tea one", "tea two"])
        XCTAssertEqual(newest.map { $0.value("text") }, ["tea two", "tea one"])
        XCTAssertNotEqual(wrong.code, 0)
    }

    func testTheWordsOfASearchPickTheSpotTheAgeAndTheOrder() async throws {
        _ = try await add(["text=tea old"])
        clock.advance(by: 2 * 86_400)
        _ = try await add(["text=tea one"])
        _ = try await add(["text=tea elsewhere"], of: "other")
        clock.advance(by: 1)
        _ = try await add(["text=tea two"])

        let found = try await listed(["--all", "--search", "spot:notes since:1d sort:oldest tea"], of: "reader")
        let sort = try await call(["list", "--search", "sort:best "])
        let since = try await call(["list", "--search", "since:soon "])

        XCTAssertEqual(found.map { $0.value("text") }, ["tea one", "tea two"])
        XCTAssertEqual(sort.errors, "sort: takes newest or oldest.\n")
        XCTAssertEqual(since.errors, "since: takes an age, such as 30m, 2h or 7d, or today.\n")
        XCTAssertEqual(sort.code, 2)
    }

    func testASessionListsOnlyUnderIsSession() throws {
        let timeline = Timeline(folder: store)
        let now = Date()
        _ = try timeline.add(Timeline.Draft(kind: .text, values: ["copied"]), of: "clipboard", at: now)
        var visit = Timeline.Draft(kind: .text, values: ["Notes"], title: "Notes")
        visit.session = SessionPlace(flow: Flow(), query: "tea")
        _ = try timeline.add(visit, of: SpotsModel.sessionsSpot, at: now)

        let found = try ["", "Notes", "spot:notes ", "is:session ", "tag:session ", "spot:openspot "].map { text in
            try (timeline.list(TimelineSearch(text: text).query(from: Timeline.Query(), at: now), at: now) ?? []).map(\.value)
        }

        XCTAssertEqual(found, [["copied"], [], [], ["Notes"], ["Notes"], ["Notes"]])
        XCTAssertThrowsError(try TimelineSearch(text: "is:entry ").query(from: Timeline.Query(), at: now)) { error in
            XCTAssertEqual((error as? TimelineSearch.Fault)?.message, "is: takes session.")
        }
    }

    func testAWordStillTypedKeepsWhatItCouldBecomeAndNeverFails() throws {
        let timeline = Timeline(folder: store)
        let now = Date()
        _ = try timeline.add(Timeline.Draft(kind: .text, values: ["copied"]), of: "clipboard", at: now)
        _ = try timeline.add(Timeline.Draft(kind: .text, values: ["kept"], tags: ["work"]), of: "notes", at: now)
        var visit = Timeline.Draft(kind: .text, values: ["Notes"], title: "Notes")
        visit.session = SessionPlace(flow: Flow(), query: "tea")
        _ = try timeline.add(visit, of: SpotsModel.sessionsSpot, at: now)

        let found = try ["spot:cli", "spot:clipboard", "is:s", "tag:wo", "since:2", "on:2026-1", "sort:x", "-tag:w", "spot:cli ", "is:s "].map { text in
            try (timeline.list(TimelineSearch(text: text).query(from: Timeline.Query(), at: now), at: now) ?? []).map(\.value)
        }

        XCTAssertEqual(found.map { Set($0) }, [["copied"], ["copied"], ["Notes"], ["kept"], ["copied", "kept"], ["copied", "kept"], ["copied", "kept"], ["copied", "kept"], [], ["Notes"]])
        XCTAssertThrowsError(try TimelineSearch(text: "sort:x ").query(from: Timeline.Query(), at: now))
    }

    func testTagKeepsTheEntriesOfEachTagAndMinusTagLeavesThemOut() async throws {
        _ = try await add(["text=plain"])
        _ = try await add(["text=work", "tag=work"])
        _ = try await add(["text=both", "tag=work", "tag=pinned"])

        let words = ["tag:work", "-tag:work", "tag:work tag:pinned", "tag:work -tag:pinned"]
        var found: [[String]] = []
        for word in words { found.append(try await listed(["--search", word]).compactMap { $0.value("text") }) }

        let pinned = try await listed(["--search", "tag:pinned"])

        XCTAssertEqual(found.map { Set($0) }, [["work", "both"], ["plain"], ["both"], ["work"]])
        XCTAssertEqual(pinned.first?.values("tag"), ["work", "pinned"])
    }

    func testOnKeepsTheEntriesOfOneDayPartOfADayOrWeekOfTheMacsCalendar() throws {
        let timeline = Timeline(folder: store)
        let calendar = Calendar(identifier: .iso8601)
        let day = calendar.date(from: DateComponents(timeZone: .current, year: 2026, month: 11, day: 26, hour: 0))!
        let now = day.addingTimeInterval(2 * 86_400)
        for (title, hours) in [("two", 14.2), ("three", 15.5), ("before", -14.0), ("last week", -24.0 * 8)] {
            _ = try timeline.add(Timeline.Draft(kind: .text, values: [title]), of: "notes", at: day.addingTimeInterval(hours * 3_600))
        }

        let found = try ["on:2026-11-26", "on:2026-11-26-afternoon", "on:2026-W48", "on:2026-W47"].map { word in
            try (timeline.list(TimelineSearch(text: word).query(from: Timeline.Query(), at: now), at: now) ?? []).map(\.value)
        }

        XCTAssertEqual(found, [["three", "two"], ["three", "two"], ["three", "two", "before"], ["last week"]])
        for word in ["on:soon ", "on:2026-11-26T14 "] {
            XCTAssertThrowsError(try TimelineSearch(text: word).query(from: Timeline.Query(), at: now)) { error in
                XCTAssertEqual((error as? TimelineSearch.Fault)?.message, "on: takes a day, a part of a day or a week, such as 2026-11-26, 2026-11-26-morning or 2026-W48.")
            }
        }
    }

    func testTheEntriesLastThroughARelaunch() throws {
        let now = Date()
        _ = try Timeline(folder: store).add(Timeline.Draft(kind: .text, values: ["kept"]), of: "notes", at: now)

        let entries = Timeline(folder: store).list(Timeline.Query(), at: now) ?? []

        XCTAssertEqual(entries.map(\.value), ["kept"])
    }

    func testTheCopiesThatTheClipboardSpotKeptMoveToClipboardHistoryWithTheirFiles() throws {
        let now = Date()
        let long = String(repeating: "a", count: 3_000)
        _ = try Timeline(folder: store).add(Timeline.Draft(kind: .text, values: [long]), of: "clipboard", at: now)

        let entries = Timeline(folder: store).list(Timeline.Query(), at: now) ?? []

        XCTAssertEqual(entries.map(\.spot), ["clipboard-history"])
        let file = try XCTUnwrap(entries.first?.textFile)
        XCTAssertTrue(file.contains("/clipboard-history/"), file)
        XCTAssertEqual(try String(contentsOfFile: file, encoding: .utf8), long)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.appendingPathComponent("clipboard").path))
    }

    func testTheTextQueryFindsEachWordFoldedAndTheLimitCuts() async throws {
        _ = try await add(["text=Café au lait"])
        clock.advance(by: 1)
        _ = try await add(["text=Tea"])
        clock.advance(by: 1)
        _ = try await add(["text=cafe latte"])

        let found = try await listed(["--search", "CAFE"])
        let limited = try await listed(["--limit", "1"])

        XCTAssertEqual(found.map { $0.value("text") }, ["cafe latte", "Café au lait"])
        XCTAssertEqual(limited.map { $0.value("text") }, ["cafe latte"])
    }

    func testAfterListsTheEntriesThatFollowOneInTheSameOrder() async throws {
        var ids: [String] = []
        for word in ["tea one", "coffee", "tea two", "tea three"] {
            ids.append(try await add(["text=\(word)"]))
            clock.advance(by: 1)
        }

        let page = try await listed(["--after", ids[2], "--limit", "1"])
        let searched = try await listed(["--search", "tea", "--after", ids[3]])
        let gone = try await call(["list", "--after", "nothing"])

        XCTAssertEqual(page.map { $0.value("text") }, ["coffee"])
        XCTAssertEqual(searched.map { $0.value("text") }, ["tea two", "tea one"])
        XCTAssertEqual(gone.code, 1)
        XCTAssertEqual(gone.errors, "The timeline has no entry `nothing` to list after. Start again with no --after.\n")
    }

    func testGetPrintsTheWholeValueOfAnEntry() async throws {
        let long = "first\n" + String(repeating: "a", count: Timeline.heldText + 10)
        let text = try await add(["text=\(long)"])
        let link = try await add(["url=https://a.com"])
        let files = try await add(["file=/tmp/one.txt", "file=/tmp/two.txt"])

        let got = try await call(["get", text])
        let url = try await call(["get", link])
        let paths = try await call(["get", files])
        let missing = try await call(["get", "nothing"])

        XCTAssertEqual(got.code, 0, got.errors)
        XCTAssertEqual(got.output, long)
        XCTAssertEqual(url.output, "https://a.com")
        XCTAssertEqual(paths.output, "/tmp/one.txt\n/tmp/two.txt")
        XCTAssertEqual(missing.code, 1)
        XCTAssertEqual(missing.errors, "The timeline has no entry `nothing` that this spot can reach. `openspot timeline list` prints its entries.\n")
    }

    func testATextLongerThanARowKeepsItsWholeTextInAFileThatItsListNames() async throws {
        let text = String(repeating: "b", count: Timeline.rowText + 1)
        _ = try await add(["text=\(text)"])
        _ = try await add(["text=short"])

        let listed = try await listed([])
        let file = try XCTUnwrap(listed.first { $0.value("text") == text }?.value("text.file"))

        XCTAssertEqual(try String(contentsOfFile: file, encoding: .utf8), text)
        XCTAssertNil(listed.first { $0.value("text") == "short" }?.value("text.file"))
    }

    func testASpotReadsOnlyItsOwnTimelineAndAnotherNeedsRead() async throws {
        _ = try await add(["text=mine"])
        _ = try await add(["text=theirs"], of: "other")

        let own = try await listed(of: "other")
        let refused = try await call(["list", "--spot", "notes"], of: "other")
        let all = try await listed(["--all"], of: "reader")

        XCTAssertEqual(own.map { $0.value("text") }, ["theirs"])
        XCTAssertNotEqual(refused.code, 0)
        XCTAssertEqual(Set(all.compactMap { $0.value("text") }), ["mine", "theirs"])
    }

    func testASpotThatListsItsSpotsReadsOnlyTheirTimelines() async throws {
        try script("lister", toml: "title = 'Lister'\nuses = { timeline = '' }\n[uses.spots]\nnotes = 'Reads your notes.'", "printf 'item=l\\ntitle=L\\n'")
        await model.reload()
        let mine = try await add(["text=mine"])
        let theirs = try await add(["text=theirs"], of: "other")

        let listed = try await call(["list", "--spot", "notes"], of: "lister")
        let unlisted = try await call(["list", "--spot", "other"], of: "lister")
        let all = try await call(["list", "--all"], of: "lister")
        let got = try await call(["get", mine], of: "lister")
        let refused = try await call(["get", theirs], of: "lister")

        XCTAssertEqual(TextBlock.blocks(in: listed.output).map { $0.value("text") }, ["mine"])
        XCTAssertNotEqual(unlisted.code, 0)
        XCTAssertNotEqual(all.code, 0)
        XCTAssertTrue(all.errors.contains("[uses.spots]"), all.errors)
        XCTAssertEqual(got.output, "mine")
        XCTAssertNotEqual(refused.code, 0)
    }

    func testAnAddOrAForgetRunsTheShowOfAnOpenSheetThatReadsTheTimeline() async throws {
        let id = try await add(["text=gone"])
        _ = try await listed(["--all"], of: "reader")
        model.isShown = true
        model.panelWillShow()
        model.press("reader")
        try await wait("the open sheet") { self.model.transition.phase == .open && self.shows >= 1 }
        try await wait("the end of each call") { self.model.runsByID["reader"]?.calls.isEmpty == true }
        let before = shows

        _ = try await add(["text=fresh"])

        try await wait("the show after the add") { self.shows == before + 1 }

        let answer = try await call(["forget", id], of: "reader")

        XCTAssertEqual(answer.code, 0, answer.errors)
        try await wait("the show after the forget") { self.shows == before + 2 }
    }

    func testARemovedSpotNoLongerReadsTheTimeline() async throws {
        _ = try await listed(["--all"], of: "reader")
        XCTAssertEqual(model.runs.timeline.readers(of: "notes"), ["reader"])

        try FileManager.default.removeItem(at: spots.appendingPathComponent("reader.spot"))
        await model.reload()

        XCTAssertEqual(model.runs.timeline.readers(of: "notes"), [])
    }

    func testAnAddRunsNoShowOfAClosedSheet() async throws {
        _ = try await listed(["--all"], of: "reader")

        _ = try await add(["text=fresh"])
        _ = try await listed(["--all"], of: "reader")

        XCTAssertEqual(shows, 0)
    }

    private var shows: Int {
        ((try? String(contentsOf: folder.appendingPathComponent("shows"), encoding: .utf8)) ?? "").split(separator: "\n").count
    }
}
