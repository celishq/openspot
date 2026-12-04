import XCTest
@testable import OpenspotCore

@MainActor
final class SnoozePanelTests: AttachmentCase {
    private let reads = FakeReads()
    private let tab = ActionKey(name: "tab")

    private var tools: URL {
        folder.appendingPathComponent("tools", isDirectory: true)
    }

    override func setUp() async throws {
        try await super.setUp()
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.spot("snooze"), to: core.appendingPathComponent("snooze.spot"))
        try FileManager.default.createDirectory(at: tools, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Bundle(for: Self.self).bundleURL.deletingLastPathComponent().appendingPathComponent("openspot"), to: tools.appendingPathComponent("openspot"))
        let files = AppPlaces(
            environment: ["OPENSPOT_SPOTS": spots.path, "OPENSPOT_CONFIG": folder.appendingPathComponent("config").path, "OPENSPOT_CORE": core.path],
            home: folder,
            defaults: defaults
        )
        model.quit()
        let environment = ProcessInfo.processInfo.environment.merging(["PATH": "\(tools.path):/usr/bin:/bin"]) { _, new in new }
        model = SpotsModel(host: host, files: files, runs: SpotRuns(environment: environment, stopPause: stopPause, timers: folder.appendingPathComponent("config/timers.json"), timeline: files.timeline))
        host.model = model
        model.runs.api = CommandAPI(mac: Mac(reads: reads), places: model.files, app: ModelApp(model: model), runs: model.runs)
        reads.set(front: "com.apple.Safari", installed: ["com.apple.Safari"], answers: ["return {URL of front_tab": ["https://example.com/a", "Example page"], "close front_tab": ["true"]])
        try? FileManager.default.removeItem(at: data)
    }

    private func answer(_ words: [String], asSnooze: Bool = true) async throws -> String {
        let api = try XCTUnwrap(model.runs.api)
        let caller = asSnooze ? SpotCaller(spot: try XCTUnwrap(model.sheets["snooze"]?.spot)) : nil
        let work = try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: folder.path, caller: caller), input: { "" }))
        return await work().output
    }

    private func timers() async throws -> String {
        try await answer(["timer", "list"])
    }

    private var data: URL {
        ScriptProcess.dataFolder(base: ProcessInfo.processInfo.environment, dataName: "snooze")
    }

    private func kept() async throws -> String {
        try await answer(["file", "read", "snoozed.json"])
    }

    private func timeline() async throws -> String {
        try await answer(["timeline", "list"])
    }

    private var closed: [String] {
        reads.scripts.filter { $0.contains("close front_tab") }
    }

    private var opened: [String] {
        reads.scripts.filter { $0.contains("open location") }
    }

    private var rows: [SpotItem] {
        model.sheets["snooze"]?.list.shown ?? []
    }

    private func openSnooze(until fact: @escaping () -> Bool = { true }, tiles: Bool = true) async throws {
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.press("snooze")
        try await wait("the sheet of Snooze") { self.model.openSheetID == "snooze" && self.titles.contains("Tomorrow") == tiles && fact() }
    }

    private var header: (title: String?, detail: String?) {
        (model.sheets["snooze"]?.sheetState.title, model.sheets["snooze"]?.sheetState.subtitle)
    }

    private func press(_ run: String) {
        model.sheets["snooze"]?.list.select(run: run)
        model.runSelectedItem()
    }

    private var tomorrowMorning: String {
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date()))!
        return ISO8601DateFormatter().string(from: calendar.date(bySettingHour: 8, minute: 0, second: 0, of: day)!)
    }

    func testShowWaitingInTheMenuOfTheSheetShowsTheWaitingPageAndKeepsThePanel() async throws {
        await model.reload()
        _ = try await answer(["timer", "add", "2099-01-01T08:00:00Z", "back", "url=https://example.com/other", "title=Other", "browser=com.apple.Safari", "key=snooze-a"])
        try await openSnooze()
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let row = try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == "Show Waiting" })

        model.pressMenu(row: row)

        try await wait("the waiting page") { self.rows.contains { $0.title == "Other" } }
        XCTAssertEqual(host.dismissals, 0)
    }

    func testHowSnoozeWorksInTheMenuOfTheSheetShowsItsPageAndKeepsThePanel() async throws {
        try await openSnooze()
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let row = try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == "How Snooze Works" }, "\(model.menu?.shown.map(\.title) ?? [])")

        model.pressMenu(row: row)

        try await wait("the page of how it works") { self.rows.compactMap(\.symbol).count == 6 && self.rows.first?.title.hasPrefix("Pick a time") == true }
        XCTAssertEqual(host.dismissals, 0)
    }

    func testShowWaitingInTheMenuOfTheCardOpensTheWaitingPageAndKeepsThePanel() async throws {
        _ = try model.files.config.change {
            $0.arrangement.arrange(["snooze"])
            $0.arrangement.set(isOnPanel: true, of: "snooze")
        }
        await model.reload()
        _ = try await answer(["timer", "add", "2099-01-01T08:00:00Z", "back", "url=https://example.com/other", "title=Other", "browser=com.apple.Safari", "key=snooze-a"])
        model.isShown = true
        model.panelWillShow()
        try await wait("the card of Snooze") { self.model.visible.contains { $0.id == "snooze" } }
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "snooze" })
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let row = try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == "Show Waiting" }, "\(model.menu?.shown.map(\.title) ?? [])")

        model.pressMenu(row: row)

        try await wait("the waiting page") { self.model.openSheetID == "snooze" && self.rows.contains { $0.title == "Other" } }
        XCTAssertEqual(host.dismissals, 0)
    }

    func testReturnOnSnoozeShowsTheFrontTabWithItsAppAboveTheNineTiles() async throws {
        try await openSnooze()

        XCTAssertEqual(header.title, "Snooze “Example page”")
        XCTAssertEqual(header.detail, "Closes the tab, and opens it again in Safari at the time you pick")
        XCTAssertNil(model.sheets["snooze"]?.partsRect)
        XCTAssertEqual(model.sheets["snooze"]?.sheetRect.height, SpotTokens.sheetRect(rows: 9, perLine: 3).height)
        XCTAssertEqual(rows.map(\.title), ["In an Hour", "Later", "Evening", "Tomorrow", "Weekend", "Next Week", "In a Month", "Someday", "Pick Date"])
    }

    func testATileSnoozesTheFrontTabClosesItAndItsTimelineSaysItWaits() async throws {
        try await openSnooze()

        press("tomorrow")

        try await wait("the toast after the closed tab") { self.host.confirms.contains("Snoozed the tab.") }
        XCTAssertEqual(closed.count, 1)
        let list = try await timers()
        XCTAssertTrue(list.contains("at=\(tomorrowMorning)"), list)
        XCTAssertTrue(list.contains("input.key=snooze-"), list)
        XCTAssertFalse(list.contains("input.url="), list)
        let items = try await kept()
        XCTAssertTrue(items.contains(#""https://example.com/a""#), items)
        XCTAssertTrue(items.contains(#""title": "Example page""#), items)
        XCTAssertTrue(items.contains(#""browser": "com.apple.Safari""#), items)
        let history = try await timeline()
        XCTAssertTrue(history.contains("url=https://example.com/a"), history)
        XCTAssertTrue(history.contains("detail=Waiting until "), history)
    }

    func testATypedTimeIsTheFirstTileAndSnoozesUntilThen() async throws {
        try await openSnooze()
        let sheet = try XCTUnwrap(model.sheets["snooze"])

        sheet.search("2h")
        try await wait("the tile of the typed time") { self.rows.first?.run.contains("T") == true }
        sheet.search("tom")
        try? await wait("second") { self.rows.map(\.title) == ["Tomorrow"] }
        XCTAssertEqual(rows.map(\.title), ["Tomorrow"], "second search")
        sheet.search("2h")
        try await wait("third") { self.rows.first?.run.contains("T") == true }
        let typed = try XCTUnwrap(rows.first?.run)
        press(typed)

        try await wait("the toast after the closed tab") { self.host.confirms.contains("Snoozed the tab.") }
        let at = try XCTUnwrap(ISO8601DateFormatter().date(from: typed))
        XCTAssertEqual(at.timeIntervalSinceNow, 2 * 3600, accuracy: 120)
    }

    func testWithNothingInFrontItAsksForAReminderWithNoTilesUntilWordsAreTyped() async throws {
        reads.set(front: "com.apple.TextEdit", installed: ["com.apple.TextEdit"])
        try await openSnooze(until: { self.header.title == "Snooze a reminder" && self.header.detail == "Type what and when, such as call mom 2h" }, tiles: false)
        XCTAssertEqual(rows.map(\.title), [])

        let sheet = try XCTUnwrap(model.sheets["snooze"])
        sheet.search("call mom")
        try await wait("the tiles for the note") { self.header.title == "Snooze “call mom”" && self.titles.contains("Tomorrow") }
        sheet.search("call mom 2h")
        try await wait("the note") { self.header.title == "Snooze “call mom”" && self.rows.count == 1 && self.rows.first?.run.contains("T") == true }
        press(try XCTUnwrap(rows.first?.run))

        try await wait("the toast of the note") { self.host.confirms.contains("Snoozed the text.") }
        let items = try await kept()
        XCTAssertTrue(items.contains(#""call mom""#), items)
    }

    private func chip(_ words: String, row title: String) async throws {
        try source(adds: words)
        await open()
        try await wait("the value of the chip") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(tab))
        let row = try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == title }, "\(model.menu?.shown.map(\.title) ?? [])")
        model.pressMenu(row: row)
    }

    func testSnoozeOnAChipOpensTheSheetOnItAndATileSnoozesIt() async throws {
        reads.set(front: "com.apple.Safari", installed: ["com.apple.Safari"], answers: ["return {URL of front_tab": ["https://example.com/a", "Example page"]])
        try await chip("url=https://example.com/other title=Other app=com.apple.Safari", row: "Snooze…")
        try await wait("the sheet on the chip") { self.model.openSheetID == "snooze" && self.header.title == "Snooze “Other”" && self.titles.contains("Tomorrow") }

        press("tomorrow")

        try await wait("the toast of the link") { self.host.confirms.contains("Snoozed the link.") }
        XCTAssertTrue(closed.allSatisfy { $0.contains(#"is not "https://example.com/other""#) }, "\(closed)")
        let items = try await kept()
        XCTAssertTrue(items.contains(#""https://example.com/other""#), items)
    }

    func testSnoozeOnAChipOfTheClipboardOpensTheSheetOnTheCopiedText() async throws {
        let board = FakeClipboard()
        model.runs.api = CommandAPI(mac: Mac(clipboard: board, reads: reads), places: model.files, app: ModelApp(model: model), runs: model.runs)
        reads.set(front: "com.apple.TextEdit", installed: ["com.apple.TextEdit"])
        board.copy("hotkeys of cmd+1 to run spots")
        try script("copy", toml: "title = 'copy'\nuses = ['attachment', 'clipboard']\n\n[on]\n\"panel.open\" = true", """
        case "$1" in
          show) \(cli) attachment add clipboard; echo $? >> '\(path("done"))' ;;
        esac
        """)
        await open()
        try await wait("the value of the copy") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(tab))
        model.pressMenu(row: try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == "Snooze…" }, "\(model.menu?.shown.map(\.title) ?? [])"))

        try await wait("the sheet on the copied text") { self.model.openSheetID == "snooze" && self.header.title == "Snooze “hotkeys of cmd+1 to run spots”" }
    }

    func testSnoozeForAnHourOnAChipOfFilesKeepsOneTimerForThem() async throws {
        for name in ["one.pdf", "two.pdf"] { FileManager.default.createFile(atPath: path(name), contents: Data()) }
        host.frontApp = FrontApp(bundleID: "com.apple.finder")
        try await chip("file='\(path("one.pdf"))' file='\(path("two.pdf"))'", row: "Snooze for an hour")

        try await wait("the toast of the files") { self.host.confirms.contains("Snoozed 2 files.") }
        let list = try await timers()
        XCTAssertEqual(list.components(separatedBy: "item=").count - 1, 1, list)
        let items = try await kept()
        XCTAssertTrue(items.contains(path("one.pdf")) && items.contains(path("two.pdf")), items)
    }

    func testTheWaitingPageListsWhatWaitsAndReturnBringsALinkBackIntoItsBrowserAndItsTimeline() async throws {
        await model.reload()
        _ = try await answer(["timer", "add", "2099-01-01T08:00:00Z", "back", "url=https://example.com/other", "title=Other", "browser=com.apple.Safari", "key=snooze-a"])
        try await openSnooze()
        _ = try await answer(["route", "push", "waiting", "--title", "Waiting"])
        try await wait("the waiting page") { self.rows.contains { $0.title == "Other" && $0.subtitle?.hasPrefix("Until Thu, Jan 1, ") == true } }

        let id = try XCTUnwrap(rows.last?.run)
        press(id)

        try await wait("the link opened again") { self.opened.count == 1 && self.opened[0].contains("https://example.com/other") }
        try await wait("the toast of the way back") { self.host.confirms.contains("Opened Other again.") }
        let list = try await timers()
        XCTAssertFalse(list.contains("item=\(id)"), list)
        let history = try await timeline()
        XCTAssertTrue(history.contains("detail=Back since "), history)
    }

    func testASnoozedTabWaitsOnTheWaitingPageAndReturnBringsItBackAndForgetsIt() async throws {
        try await openSnooze()
        press("tomorrow")
        try await wait("the toast after the closed tab") { self.host.confirms.contains("Snoozed the tab.") }
        try await openSnooze()
        _ = try await answer(["route", "push", "waiting", "--title", "Waiting"])
        try await wait("the waiting page") { self.rows.contains { $0.title == "Example page" && $0.subtitle?.hasPrefix("Until ") == true } }

        press(try XCTUnwrap(rows.first { $0.title == "Example page" }?.run))

        try await wait("the link opened again") { self.opened.count == 1 && self.opened[0].contains("https://example.com/a") }
        let list = try await timers()
        XCTAssertFalse(list.contains("item="), list)
        let items = try await kept()
        XCTAssertFalse(items.contains("https://example.com/a"), items)
    }

    func testAKeptItemComesBackWhenItsTimerEndsAndLeavesTheDataFolder() async throws {
        try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
        try #"[{"key": "snooze-c", "at": "2020-01-01T00:00:00Z", "kind": "text", "values": ["Call Ann"], "title": "A note", "browser": "", "app": ""}]"#.write(to: data.appendingPathComponent("snoozed.json"), atomically: true, encoding: .utf8)
        await model.reload()

        _ = try await answer(["timer", "add", "2020-01-01T00:00:00Z", "back", "key=snooze-c"])

        try await wait("the toast of the way back") { self.host.confirms.contains("A note is back. Press `⌘Y` on Snooze to find it.") }
        let items = try await kept()
        XCTAssertFalse(items.contains("snooze-c"), items)
    }

    func testAnEndedTimerOfATextSaysItIsBackInTheTimeline() async throws {
        await model.reload()

        _ = try await answer(["timer", "add", "2020-01-01T00:00:00Z", "back", "text=Call Ann", "title=A note", "key=snooze-b"])

        try await wait("the toast of the way back") { self.host.confirms.contains("A note is back. Press `⌘Y` on Snooze to find it.") }
        let history = try await timeline()
        XCTAssertTrue(history.contains("text=Call Ann"), history)
        XCTAssertTrue(history.contains("detail=Back since "), history)
        XCTAssertEqual(opened, [])
    }

    func testAPickForAnotherSpotGivesItTheTimeAndSnoozesNothing() async throws {
        try script("asker", toml: "title = 'Asker'\n[bindings]\npicker = { spot = 'snooze' }", """
        case "$1" in
          show) printf 'text=x\\ntitle=Asker\\n' ;;
          *) '\(tools.path)/openspot' run picker.pick title="A thing" --out until > '\(folder.path)/out'; echo $? >> '\(folder.path)/done' ;;
        esac
        """)
        await model.reload()
        try XCTUnwrap(model.sheets["asker"]).pressCard()
        try await wait("the tiles") { self.model.openSheetID == "snooze" && self.titles.contains("Tomorrow") }

        press("tomorrow")

        try await wait("the end of the run") { self.log("done").count == 1 }
        XCTAssertEqual(ISO8601DateFormatter().date(from: log("out").first ?? ""), ISO8601DateFormatter().date(from: tomorrowMorning))
        XCTAssertEqual(closed, [])
        let list = try await timers()
        XCTAssertFalse(list.contains("item="), list)
    }
}
