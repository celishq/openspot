import XCTest
@testable import OpenspotCore

@MainActor
final class RemindersPanelTests: AttachmentCase {
    private let reads = FakeReads()
    private let tab = ActionKey(name: "tab")
    private let family = CalendarList(id: "7D10", title: "Family", account: "iCloud", color: nil)
    private let kept = CalendarList(id: "B200", title: "Openspot", account: "iCloud", color: nil)
    private var store = FakeReminderStore()
    private let links = OpenedLinks()

    private var tools: URL {
        folder.appendingPathComponent("tools", isDirectory: true)
    }

    override func runs(files: AppPlaces) -> SpotRuns {
        let environment = runEnvironment.merging(["PATH": "\(tools.path):/usr/bin:/bin"]) { _, new in new }
        return SpotRuns(environment: environment, stopPause: stopPause, timers: folder.appendingPathComponent("config/timers.json"), timeline: files.timeline)
    }

    override func setUp() async throws {
        try await super.setUp()
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.spot("reminders"), to: core.appendingPathComponent("reminders.spot"))
        try BuiltClient.copy(to: tools.appendingPathComponent("openspot"))
        reads.set(front: "com.apple.Safari", installed: ["com.apple.Safari"], answers: ["return {URL of front_tab": ["https://example.com/a", "Example page"], "close front_tab": ["true"]])
        use(FakeReminderStore(lists: [family], defaultList: family))
    }

    private func use(_ store: FakeReminderStore, clipboard: FakeClipboard? = nil) {
        self.store = store
        listen(CommandAPI(mac: Mac(reminders: FakeReminders(opened: { [links] in links.add($0) }, kept: store), clipboard: clipboard, reads: reads), places: model.files, app: ModelApp(model: model), runs: model.runs))
    }

    private func answer(_ words: [String]) async throws -> String {
        let api = try XCTUnwrap(model.runs.api)
        let caller = SpotCaller(spot: try XCTUnwrap(model.runsByID["reminders"]?.spot))
        let work = try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: folder.path, caller: caller)))
        return await work().output
    }

    private func timers() async throws -> String {
        try await answer(["timer", "list"])
    }

    private func isTimed(only date: Date) -> Bool {
        let times = model.runs.timers.of("reminders").compactMap(\.at)
        return times.count == 1 && abs(times[0].timeIntervalSince(date)) < 1
    }

    private var closed: [String] {
        reads.scripts.filter { $0.contains("close front_tab") }
    }

    private var opened: [String] {
        reads.scripts.filter { $0.contains("open location") }
    }

    private var rows: [SpotItem] {
        model.runsByID["reminders"]?.list.shown ?? []
    }

    private var header: (title: String?, detail: String?) {
        (model.runsByID["reminders"]?.sheetState.title, model.runsByID["reminders"]?.sheetState.subtitle)
    }

    private func press(_ run: String) {
        model.runsByID["reminders"]?.list.select(run: run)
        model.runSelectedItem()
    }

    private var tomorrowMorning: Date {
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date()))!
        return calendar.date(bySettingHour: 8, minute: 0, second: 0, of: day)!
    }

    private func reminder(_ id: String, _ title: String, due: Date?, url: String? = nil, notes: String = "") -> Reminder {
        Reminder(id: id, title: title, due: due, isAllDay: false, list: kept, doneAt: nil, url: url.flatMap(URL.init(string:)), notes: notes)
    }

    private func chip(_ words: String) async throws -> [String] {
        try source(adds: words)
        await open()
        try await wait("the value of the chip") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(tab))
        return model.menu?.shown.map(\.title) ?? []
    }

    private func pressMenu(_ title: String) throws {
        model.pressMenu(row: try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == title }, "\(model.menu?.shown.map(\.title) ?? [])"))
    }

    private func openReminders(until fact: @escaping () -> Bool) async throws {
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.press("reminders")
        try await wait("the sheet of Reminders") { self.model.openSheetID == "reminders" && fact() }
    }

    func testRemindMeOnALinkChipShowsTheTilesAndATileKeepsItSilentInTheOpenspotListWithATimer() async throws {
        let menu = try await chip("url=https://example.com/other title=Other")
        XCTAssertTrue(menu.contains("Remind Me…") && menu.contains("Remind Me in an Hour"), "\(menu)")
        XCTAssertFalse(menu.contains("Mark as Done") || menu.contains("Remove"), "\(menu)")
        try pressMenu("Remind Me…")
        try await wait("the tiles on the chip") { self.model.openSheetID == "reminders" && self.header.title == "Remind me of “Other”" && self.titles.contains("Tomorrow") }
        XCTAssertEqual(header.detail, "Opens the link again at the time you pick")
        XCTAssertTrue(["Weekend", "Next Week", "Someday"].allSatisfy(titles.contains), "\(titles)")
        XCTAssertFalse(titles.contains("Pick Date"), "\(titles)")

        press("tomorrow")

        try await wait("the toast of the link") { self.host.confirms.contains { $0.hasPrefix("Snoozed the link until ") } }
        let made = try XCTUnwrap(store.added.first)
        XCTAssertEqual(made.title, "Other")
        XCTAssertEqual(made.url, URL(string: "https://example.com/other"))
        XCTAssertEqual(made.due, tomorrowMorning)
        XCTAssertEqual(made.list.title, "Openspot")
        XCTAssertEqual(store.madeLists, ["Openspot"])
        XCTAssertEqual(store.alerts, [false])
        XCTAssertEqual(closed, [])
        try await wait("one timer at its time") { self.isTimed(only: self.tomorrowMorning) }
        XCTAssertEqual(reads.scripts.filter { $0.contains("front window") && !$0.contains("close") }, [], "no tab is read before a tile is pressed")
    }

    func testTheTabOfALinkFromABrowserClosesWhenItIsKept() async throws {
        _ = try await chip("url=https://example.com/a title=Example\\ page app=com.apple.Safari")
        try pressMenu("Remind Me…")
        try await wait("the tiles on the tab") { self.header.detail == "Closes the tab, and opens it again at the time you pick" && self.titles.contains("Someday") }

        press("someday")

        try await wait("the toast of the tab") { self.host.confirms.contains("Snoozed the tab until Someday.") }
        XCTAssertEqual(closed.count, 1)
        XCTAssertEqual(store.added.map(\.due), [nil])
        let list = try await timers()
        XCTAssertFalse(list.contains("item="), list)
    }

    func testRemindMeInAnHourOnATabClosesItAndKeepsItsLinkInTheNotes() async throws {
        _ = try await chip("url=https://example.com/a title=Example\\ page app=com.apple.Safari")

        try pressMenu("Remind Me in an Hour")

        try await wait("the toast of the tab") { self.host.confirms.contains { $0.hasPrefix("Snoozed the tab until ") } }
        XCTAssertEqual(closed.count, 1)
        let made = try XCTUnwrap(store.added.first)
        XCTAssertEqual(made.url, URL(string: "https://example.com/a"))
        XCTAssertEqual(made.notes, "https://example.com/a")
    }

    func testRemindMeInAnHourOnATextKeepsItsFirstLineAsTitleAndTheWholeTextAsNotesWithAnAlert() async throws {
        let board = FakeClipboard()
        use(FakeReminderStore(lists: [family], defaultList: family), clipboard: board)
        board.copy("Call Ann\nabout the flat")
        try script("copy", toml: "title = 'copy'\nuses = { attachment = '', clipboard-read = '' }\n\n[on]\n\"openspot.panel.open\" = true", """
        case "$1" in
          show) \(cli) attachment add clipboard; echo $? >> '\(path("done"))' ;;
        esac
        """)
        await open()
        try await wait("the value of the copy") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(tab))

        try pressMenu("Remind Me in an Hour")

        try await wait("the toast of the text") { self.host.confirms.contains { $0.hasPrefix("Snoozed the text until ") } }
        let made = try XCTUnwrap(store.added.first)
        XCTAssertEqual(made.title, "Call Ann")
        XCTAssertEqual(made.notes, "Call Ann\nabout the flat")
        XCTAssertEqual(try XCTUnwrap(made.due).timeIntervalSinceNow, 3600, accuracy: 120)
        XCTAssertEqual(store.alerts, [true])
    }

    func testTheLinkOfAReminderOffersItsOwnVerbsAndAnHourMovesItFromNowWithItsAlert() async throws {
        let other = Reminder(id: "9C41", title: "Call mom", due: Date(timeIntervalSinceNow: -3600), isAllDay: false, list: family, doneAt: nil)
        use(FakeReminderStore(reminders: [other], lists: [family, kept], defaultList: family))
        let menu = try await chip("url=x-apple-reminderkit://REMCDReminder/9C41 title=Call\\ mom")

        XCTAssertTrue(["Remind Me…", "Remind Me in an Hour", "Mark as Done", "Remove"].allSatisfy(menu.contains), "\(menu)")
        XCTAssertFalse(menu.contains("Change Date…"), "\(menu)")
        try pressMenu("Remind Me in an Hour")

        try await wait("the move") { self.store.moves.count == 1 }
        XCTAssertEqual(store.moves[0].id, "9C41")
        XCTAssertEqual(store.moves[0].due.timeIntervalSinceNow, 3600, accuracy: 120)
        XCTAssertTrue(store.moves[0].isAlerted)
        XCTAssertEqual(store.added, [])
    }

    func testRemindMeOnAKeptLinkOpensTheTilesWithNoSomedayAndATileMovesItSilentAndSetsItsTimer() async throws {
        use(FakeReminderStore(reminders: [reminder("9C41", "Call mom", due: Date(), url: "https://example.com/a")], lists: [family, kept], defaultList: family))
        _ = try await chip("url=x-apple-reminderkit://REMCDReminder/9C41 title=Call\\ mom")
        try pressMenu("Remind Me…")
        try await wait("the tiles of the move") { self.header.title == "Change the date of “Call mom”" && self.titles.contains("Tomorrow") }
        XCTAssertFalse(titles.contains("Someday"), "\(titles)")

        press("tomorrow")

        try await wait("the move") { self.store.moves.count == 1 }
        XCTAssertEqual(store.moves, [.init(id: "9C41", due: tomorrowMorning, isAllDay: false, isAlerted: false)])
        try await wait("the timer of the new time") { self.isTimed(only: self.tomorrowMorning) }
    }

    func testMarkAsDoneTicksTheReminderOfTheLink() async throws {
        use(FakeReminderStore(reminders: [reminder("9C41", "Call mom", due: Date())], lists: [family, kept], defaultList: family))
        _ = try await chip("url=x-apple-reminderkit://REMCDReminder/9C41 title=Call\\ mom")

        try pressMenu("Mark as Done")

        try await wait("the tick") { self.store.marks == [.init(id: "9C41", isDone: true)] }
    }

    func testTheSpotListsWhatWaitsAndReturnOpensALinkAgainAndTicksIt() async throws {
        use(FakeReminderStore(reminders: [
            reminder("b", "Someday read", due: nil, url: "https://example.com/b"),
            reminder("a", "Slow reading", due: Date(timeIntervalSinceNow: 86400), url: "https://example.com/a"),
            Reminder(id: "c", title: "Not ours", due: Date(), isAllDay: false, list: family, doneAt: nil)
        ], lists: [family, kept], defaultList: family))
        try await openReminders { self.rows.map(\.title) == ["Slow reading", "Someday read"] }
        XCTAssertEqual(rows.last?.subtitle, "Someday")

        press("x-apple-reminderkit://REMCDReminder/a")

        try await wait("the link opened again") { self.opened.count == 1 && self.opened[0].contains("https://example.com/a") }
        try await wait("the tick") { self.store.marks == [.init(id: "a", isDone: true)] }
    }

    func testWithNothingWaitingTheSheetTeachesWithFactsAndItsOneButtonOpensReminders() async throws {
        try await openReminders { self.model.openParts?.parts.contains { $0.id == "open-list" } == true }
        let parts = try XCTUnwrap(model.openParts?.parts)

        XCTAssertEqual(parts.first { $0.id == "title" }?.title, "Nothing waiting yet")
        XCTAssertEqual(parts.filter { $0.id.hasSuffix("-title") }.map(\.title), ["Press Tab on a link or text", "Or type a reminder", "It comes back on time"])
        XCTAssertEqual(rows, [])
        model.pressPart(try XCTUnwrap(parts.first { $0.id == "open-list" }))

        try await wait("Reminders opened") { self.links.links == [URL(string: "x-apple-reminderkit://")] }
    }

    func testWordsTypedInTheSheetPreviewAReminderInItsListAndReturnAddsIt() async throws {
        use(FakeReminderStore(lists: [family, kept], defaultList: family))
        try await openReminders { self.model.openParts?.parts.contains { $0.id == "open-list" } == true }

        model.search("Call Ann tomorrow 9am")
        try await wait("the preview") { self.rows.first?.run == "add-reminder" }
        XCTAssertEqual(rows.first?.title, "Call Ann")
        press("add-reminder")

        try await wait("the reminder") { self.store.added.count == 1 }
        XCTAssertEqual(store.added.first?.list.title, "Openspot")
        XCTAssertEqual(store.added.first?.title, "Call Ann")
    }

    func testRemoveDeletesAWaitingReminder() async throws {
        use(FakeReminderStore(reminders: [reminder("a", "Slow reading", due: nil, url: "https://example.com/a")], lists: [family, kept], defaultList: family))
        try await openReminders { self.rows.map(\.title) == ["Slow reading"] }

        XCTAssertTrue(model.handleKey(ActionKey(name: "backspace", isCommand: true)))

        try await wait("the removal") { self.store.removed == ["a"] }
    }

    func testTheTimerOpensEachLinkWhoseTimeCameAndTicksItAndWaitsOnceForTheNextLink() async throws {
        let later = Date(timeIntervalSinceNow: 7200)
        use(FakeReminderStore(reminders: [
            reminder("due", "Due now", due: Date(timeIntervalSinceNow: -60), url: "https://example.com/due"),
            reminder("next", "Next", due: later, url: "https://example.com/next"),
            reminder("last", "Last", due: Date(timeIntervalSinceNow: 86400), url: "https://example.com/last"),
            reminder("text", "A text", due: Date(timeIntervalSinceNow: 600))
        ], lists: [family, kept], defaultList: family))
        await model.reload()

        _ = try await answer(["timer", "add", "2020-01-01T00:00:00Z", "back"])

        try await wait("the link opened again") { self.opened.count == 1 && self.opened[0].contains("https://example.com/due") }
        try await wait("the tick") { self.store.marks == [.init(id: "due", isDone: true)] }
        try await wait("one timer for the next link") { self.isTimed(only: later) }
        XCTAssertEqual(opened.count, 1)
    }

    func testShowWithNoReminderOpensReminders() async throws {
        await model.reload()

        _ = try await answer(["reminders", "show"])

        XCTAssertEqual(links.links, [URL(string: "x-apple-reminderkit://")])
    }

    func testAPickForAnotherSpotGivesItTheTimeAndKeepsNothing() async throws {
        try script("asker", toml: "title = 'Asker'\n[bindings]\npicker = { spot = 'reminders' }", """
        case "$1" in
          show) printf 'text=x\\nvalue=Asker\\n' ;;
          *) '\(tools.path)/openspot' run picker.pick title="A thing" --out until > '\(folder.path)/out'; echo $? >> '\(folder.path)/done' ;;
        esac
        """)
        await model.reload()
        try XCTUnwrap(model.runsByID["asker"]).pressCard()
        try await wait("the tiles") { self.model.openSheetID == "reminders" && self.titles.contains("Tomorrow") }

        press("tomorrow")

        try await wait("the end of the run") { self.log("done").count == 1 }
        XCTAssertEqual(ISO8601DateFormatter().date(from: log("out").first ?? ""), tomorrowMorning)
        XCTAssertEqual(store.added, [])
    }
}
