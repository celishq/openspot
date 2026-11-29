import XCTest
@testable import OpenspotCore

@MainActor
final class SnoozePanelTests: PanelCase {
    private let reads = FakeReads()

    private var tools: URL {
        folder.appendingPathComponent("tools", isDirectory: true)
    }

    override func setUp() async throws {
        try await super.setUp()
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        for name in ["snooze"] {
            try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("spots/\(name).spot"), to: core.appendingPathComponent("\(name).spot"))
        }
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
        reads.set(front: "com.apple.Safari", answers: ["return {URL of front_tab": ["https://example.com/a", "Example page"], "close front_tab": ["true"]])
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

    private var closed: [String] {
        reads.scripts.filter { $0.contains("close front_tab") }
    }

    private var opened: [String] {
        reads.scripts.filter { $0.contains("open location") }
    }

    private func lines(_ name: String) -> [String] {
        ((try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    private func openSnooze() async throws {
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.press("snooze")
        try await wait("the sheet of Snooze") { self.model.openSheetID == "snooze" && self.titles.first == "Snooze Current Tab" }
    }

    private func openTheTilesOfTheTab() async throws -> SpotRun {
        try await openSnooze()
        let sheet = try XCTUnwrap(model.sheets["snooze"])
        sheet.list.select(run: "current")
        model.runSelectedItem()
        try await wait("the tiles of the tab") { self.titles.contains("Tomorrow") }
        return sheet
    }

    private var tomorrowMorning: String {
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date()))!
        return ISO8601DateFormatter().string(from: calendar.date(bySettingHour: 8, minute: 0, second: 0, of: day)!)
    }

    func testSnoozeCurrentTabOpensTheTilesAndATileSnoozesAndClosesTheTab() async throws {
        let sheet = try await openTheTilesOfTheTab()

        sheet.list.select(run: "tomorrow")
        model.runSelectedItem()

        try await wait("the toast after the closed tab") { self.host.confirms.contains("Snoozed the tab.") }
        XCTAssertEqual(closed.count, 1)
        let list = try await timers()
        XCTAssertTrue(list.contains("at=\(tomorrowMorning)"), list)
        XCTAssertTrue(list.contains("input.url=https://example.com/a"), list)
        XCTAssertTrue(list.contains("input.title=Example page"), list)
        XCTAssertTrue(list.contains("input.browser=com.apple.Safari"), list)
    }

    func testATimeTypedOnTheTilesOfTheTabIsTheFirstTileAndSnoozesUntilThen() async throws {
        let sheet = try await openTheTilesOfTheTab()

        sheet.search("2h")
        try await wait("the tile of the typed time") { sheet.list.shown.first?.run.contains("T") == true }
        let typed = try XCTUnwrap(sheet.list.shown.first?.run)
        sheet.list.select(run: typed)
        model.runSelectedItem()

        try await wait("the toast after the closed tab") { self.host.confirms.contains("Snoozed the tab.") }
        let at = try XCTUnwrap(ISO8601DateFormatter().date(from: typed))
        XCTAssertEqual(at.timeIntervalSinceNow, 2 * 3600, accuracy: 120)
    }

    private func snooze(_ action: String, _ value: AttachmentValue) async throws {
        await model.reload()
        let sheet = try XCTUnwrap(model.sheets["snooze"])
        let offer = try XCTUnwrap(sheet.spot.chipActions.first { $0.name == action && $0.fits(value) })
        let shown = host.confirms.count
        sheet.run(offer, with: value)
        try await wait("the toast of the snooze") { self.host.confirms.count > shown }
    }

    func testALinkChipThatTheFrontTabShowsIsSnoozedAndItsTabClosed() async throws {
        try await snooze("tomorrow", AttachmentValue(url: "https://example.com/a", title: "A page"))

        XCTAssertEqual(host.confirms.last, "Snoozed the tab.")
        XCTAssertEqual(closed.count, 1)
        let list = try await timers()
        XCTAssertTrue(list.contains("at=\(tomorrowMorning)"), list)
        XCTAssertTrue(list.contains("input.title=A page"), list)
    }

    func testALinkChipThatIsNotTheFrontTabClosesNoTab() async throws {
        try await snooze("week", AttachmentValue(url: "https://example.com/other", title: "Other"))

        XCTAssertEqual(host.confirms.last, "Snoozed the link.")
        XCTAssertEqual(closed, [])
        let list = try await timers()
        XCTAssertTrue(list.contains("input.url=https://example.com/other"), list)
    }

    func testATextChipAndAFilesChipKeepATimerForTheTextAndForEachFile() async throws {
        try await snooze("text-weekend", AttachmentValue(text: "two\nlines", title: "Selected"))
        try await snooze("files-tomorrow", AttachmentValue(files: FileKinds(["/a/one.pdf", "/a/two.txt"])))

        XCTAssertEqual(host.confirms.suffix(2), ["Snoozed the text.", "Snoozed 2 files."])
        let list = try await timers()
        XCTAssertTrue(list.contains("input.text=two\\nlines"), list)
        XCTAssertTrue(list.contains("input.file=/a/one.pdf"), list)
        XCTAssertTrue(list.contains("input.file=/a/two.txt"), list)
        XCTAssertTrue(list.contains("input.title=two.txt"), list)
    }

    func testTheSheetListsEachSnoozedItemAndReturnBringsALinkBackNow() async throws {
        try await snooze("week", AttachmentValue(url: "https://example.com/other", title: "Other"))
        try await openSnooze()

        XCTAssertEqual(titles, ["Snooze Current Tab", "Other"])
        let id = try XCTUnwrap(model.sheets["snooze"]?.list.shown.last?.run)
        model.sheets["snooze"]?.list.select(run: id)
        model.runSelectedItem()

        try await wait("the link opened again") { self.opened.count == 1 && self.opened[0].contains(#"tell application id "com.apple.Safari""#) && self.opened[0].contains("https://example.com/other") }
        try await wait("the toast of the way back") { self.host.confirms.contains("Opened Other again.") }
        let list = try await timers()
        XCTAssertFalse(list.contains("item=\(id)"), list)
        let timeline = try await answer(["timeline", "list"])
        XCTAssertTrue(timeline.contains("url=https://example.com/other"), timeline)
    }

    func testAnEndedTimerOfATextPutsItInTheTimelineAndSaysWhereToFindIt() async throws {
        await model.reload()

        _ = try await answer(["timer", "add", "2020-01-01T00:00:00Z", "back", "text=Call Ann", "title=A note"])

        try await wait("the toast of the way back") { self.host.confirms.contains("A note is back. Press `⌘Y` on Snooze to find it.") }
        let timeline = try await answer(["timeline", "list"])
        XCTAssertTrue(timeline.contains("text=Call Ann"), timeline)
        XCTAssertEqual(opened, [])
    }

    func testAPickForAnotherSpotGivesItTheTimeAndSnoozesNothing() async throws {
        try script("asker", toml: "title = 'Asker'\n[bindings]\npicker = { spot = 'snooze' }", """
        case "$1" in
          show) printf 'text=x\\ntitle=Asker\\n' ;;
          *) openspot run picker.pick title="A thing" --out until > '\(folder.path)/out'; echo $? >> '\(folder.path)/done' ;;
        esac
        """)
        await model.reload()
        try XCTUnwrap(model.sheets["asker"]).pressCard()
        try await wait("the tiles") { self.model.openSheetID == "snooze" && self.titles.contains("Tomorrow") }

        model.sheets["snooze"]?.list.select(run: "tomorrow")
        model.runSelectedItem()

        try await wait("the end of the run") { self.lines("done").count == 1 }
        XCTAssertEqual(try XCTUnwrap(ISO8601DateFormatter().date(from: lines("out").first ?? "")), ISO8601DateFormatter().date(from: tomorrowMorning))
        XCTAssertEqual(closed, [])
        let list = try await timers()
        XCTAssertFalse(list.contains("item="), list)
    }
}
