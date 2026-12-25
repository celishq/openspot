import XCTest
@testable import OpenspotCore

@MainActor
final class ReadUseCallTests: XCTestCase {
    private var folder: URL!
    private var runs: SpotRuns!
    private var api: CommandAPI!
    private let reads = FakeReads()
    private let board = FakeClipboard(text: "kept")

    override func setUp() async throws {
        folder = try temporaryFolder()
        runs = SpotRuns()
        api = CommandAPI(mac: Mac(clipboard: board, apps: reads, reads: reads), places: .test(["OPENSPOT_CONFIG": folder.path]), runs: runs)
    }

    private func spot(uses: Set<SpotUse> = [.context]) -> Spot {
        Spot(id: "reader", name: "Reader", url: folder.appendingPathComponent("reader.sh"), dataName: "reader", uses: uses)
    }

    private func call(_ arguments: [String], from spot: Spot? = nil, reason: String? = nil) async throws -> CommandAnswer {
        return try await api.answer(to: CommandRequest(arguments: arguments, folder: folder.path, caller: spot.map { runs.callers.issue(for: $0, reason: reason) }))
    }

    private func configure(browsers lines: String) throws {
        try "[browsers]\n\(lines)\n".write(to: folder.appendingPathComponent("config.toml"), atomically: true, encoding: .utf8)
    }

    func testABrowserOfTheConfigIsReadInTheWordsOfItsFamily() async throws {
        try configure(browsers: "\"company.thebrowser.dia\" = \"chromium\"\n\"com.kagi.kagimacOS\" = \"safari\"\n\"com.google.Chrome\" = \"safari\"")
        reads.set(front: "com.apple.TextEdit", answers: ["company.thebrowser.dia": ["https://d.com/", "D"], "com.kagi.kagimacOS": ["https://k.com/", "K"], "com.google.Chrome": ["https://c.com/", "C"]])

        let dia = try await call(["browser", "tab", "company.thebrowser.dia"])
        let kagi = try await call(["browser", "tab", "com.kagi.kagimacOS"])
        let chrome = try await call(["browser", "tab", "com.google.Chrome"])

        XCTAssertEqual([dia.output, kagi.output, chrome.output], ["url=https://d.com/\ntitle=D\napp=company.thebrowser.dia\n", "url=https://k.com/\ntitle=K\napp=com.kagi.kagimacOS\n", "url=https://c.com/\ntitle=C\napp=com.google.Chrome\n"])
        XCTAssertTrue(reads.scripts[0].contains("active tab") && reads.scripts[0].contains("title of"), reads.scripts[0])
        XCTAssertTrue(reads.scripts[1].contains("current tab") && reads.scripts[1].contains("name of"), reads.scripts[1])
        XCTAssertTrue(reads.scripts[2].contains("current tab") && reads.scripts[2].contains("name of"), reads.scripts[2])
    }

    func testTheLineOfAnUnknownBrowserNamesEachBrowserOfTheConfigByItsAppOrElseItsBundleID() async throws {
        try configure(browsers: "\"company.thebrowser.dia\" = \"chromium\"\n\"com.kagi.kagimacOS\" = \"safari\"")
        reads.set(installed: ["company.thebrowser.dia"])

        let answer = try await call(["browser", "tabs", "com.apple.TextEdit"])

        XCTAssertEqual(answer.code, 1)
        XCTAssertTrue(answer.errors.hasSuffix(", Opera, Dia and com.kagi.kagimacOS.\n"), answer.errors)
    }

    func testAccessListsTheBrowsersOfTheConfig() async throws {
        try configure(browsers: "\"company.thebrowser.dia\" = \"chromium\"")
        reads.set(installed: ["company.thebrowser.dia"], trust: .unasked)

        let answer = try await call(["access", "list"])

        XCTAssertTrue(answer.output.hasSuffix("\n\napp=company.thebrowser.dia\npath=/Applications/Dia.app\naccess=allowed\n\napp=com.apple.finder\npath=/Applications/Finder.app\naccess=allowed\n\napp=accessibility\naccess=unasked\n"), answer.output)
    }

    func testTabPrintsTheFrontTabOfTheNamedBrowserInTheWordsOfThatBrowser() async throws {
        reads.set(front: "com.apple.TextEdit", answers: ["com.apple.Safari": ["https://a.com/", "A page"], "com.google.Chrome": ["https://b.com/", "B page"]])
        let safari = try await call(["browser", "tab", "com.apple.Safari"])
        let chrome = try await call(["browser", "tab", "com.google.Chrome"])

        XCTAssertEqual(safari.output, "url=https://a.com/\ntitle=A page\napp=com.apple.Safari\n")
        XCTAssertEqual(chrome.output, "url=https://b.com/\ntitle=B page\napp=com.google.Chrome\n")
        XCTAssertEqual(reads.scripts.count, 2)
        XCTAssertTrue(reads.scripts[0].contains("current tab") && reads.scripts[0].contains("name of"), reads.scripts[0])
        XCTAssertTrue(reads.scripts[1].contains("active tab") && reads.scripts[1].contains("title of"), reads.scripts[1])
    }

    func testEachReadOfAnAppFailsWithItsUsageWithoutTheBundleID() {
        for words in [["browser", "tab"], ["browser", "tabs"], ["selection", "read"]] {
            XCTAssertEqual(CommandLineCall(arguments: words)?.value as? CallFault, .unknown(words), words.joined(separator: " "))
        }
    }

    func testTabOfAnAppThatIsNoBrowserFailsWithALineThatNamesTheBrowsers() async throws {
        for verb in ["tab", "tabs"] {
            let answer = try await call(["browser", verb, "com.apple.TextEdit"])

            XCTAssertEqual(answer.code, 1)
            XCTAssertEqual(answer.errors, "Openspot can't read the tabs of com.apple.TextEdit. It reads Safari, Safari Technology Preview, Google Chrome, Google Chrome Canary, Arc, Brave, Microsoft Edge, Vivaldi and Opera.\n")
        }
        XCTAssertEqual(reads.scripts, [])
    }

    func testTabsPrintsARecordForEachTabOfEachWindowInOneScript() async throws {
        let tabs = ["https://a.com/", "A", "1", "1", "false", "https://b.com/", "", "1", "2", "true", "https://c.com/", "C", "2", "1", "true"]
        reads.set(front: "com.apple.Safari", answers: ["com.apple.Safari": tabs])

        let answer = try await call(["browser", "tabs", "com.apple.Safari"])

        XCTAssertEqual(answer.output, """
        url=https://a.com/
        title=A
        window=1
        index=1
        active=false
        app=com.apple.Safari

        url=https://b.com/
        window=1
        index=2
        active=true
        app=com.apple.Safari

        url=https://c.com/
        title=C
        window=2
        index=1
        active=true
        app=com.apple.Safari

        """)
        XCTAssertEqual(reads.scripts.count, 1)
        XCTAssertTrue(reads.scripts[0].contains("current tab") && reads.scripts[0].contains("name of"), reads.scripts[0])
    }

    func testTabsOfABrowserReadsItWhileAnotherAppIsInFrontAndInItsOwnWords() async throws {
        reads.set(front: "com.apple.TextEdit", answers: ["com.google.Chrome": ["https://b.com/", "B", "1", "1", "true"]])

        let named = try await call(["browser", "tabs", "com.google.Chrome"])

        XCTAssertEqual(named.output, "url=https://b.com/\ntitle=B\nwindow=1\nindex=1\nactive=true\napp=com.google.Chrome\n")
        XCTAssertEqual(reads.scripts.count, 1)
        XCTAssertTrue(reads.scripts[0].contains("active tab") && reads.scripts[0].contains("title of"), reads.scripts[0])
    }

    func testSelectionOfFinderPrintsALineForEachSelectedFileThroughItsOwnReader() async throws {
        reads.set(answers: ["com.apple.finder": ["/Users/a/one.txt", "/Users/a/Two Words"]])

        let answer = try await call(["selection", "read", "com.apple.finder"])

        XCTAssertEqual(answer.output, "file=/Users/a/one.txt\nfile=/Users/a/Two Words\napp=com.apple.finder\n")
    }

    func testSelectionOfAnotherAppPrintsItsSelectedText() async throws {
        reads.set(front: "com.apple.Notes", selected: "two\nlines")

        let answer = try await call(["selection", "read", "com.apple.Notes"])

        XCTAssertEqual(answer.output, "text=two\\nlines\napp=com.apple.Notes\n")
    }

    func testSelectionOfTheFrontAppThatHidesItsTextIsCopiedAndTheClipboardIsPutBack() async throws {
        reads.set(front: "com.microsoft.VSCode")
        board.selection = "picked words"

        let answer = try await call(["selection", "read", "com.microsoft.VSCode"])

        XCTAssertEqual(answer.output, "text=picked words\napp=com.microsoft.VSCode\n")
        XCTAssertEqual([board.text(), board.types().sorted().joined()], ["kept", ClipboardContents.textType])
    }

    func testSelectionOfAnAppWhoseCopyIsOffIsNeverCopiedAndTheClipboardIsNotWritten() async throws {
        reads.set(front: "com.apple.Safari", canCopy: false)
        board.selection = "picked words"
        let count = board.count()

        let answer = try await call(["selection", "read", "com.apple.Safari"])

        XCTAssertEqual(answer.output, "")
        XCTAssertEqual(board.copies, 0)
        XCTAssertEqual(board.count(), count)
    }

    func testSelectionOfAnAppNotInFrontIsNeverCopied() async throws {
        reads.set(front: "com.apple.Notes")
        board.selection = "picked words"

        let answer = try await call(["selection", "read", "com.microsoft.VSCode"])

        XCTAssertEqual([answer.output, board.text()], ["", "kept"])
        XCTAssertEqual(board.copies, 0)
    }

    func testAppPrintsTheBundleIDNameAndPlaceOfTheFrontApp() async throws {
        reads.set(front: "com.apple.TextEdit")

        let answer = try await call(["front", "app"])

        XCTAssertEqual(answer.output, "app=com.apple.TextEdit\nname=TextEdit\npath=/Applications/TextEdit.app\n")
    }

    func testNothingToReadPrintsNothingAndEndsWell() async throws {
        let blank = { self.reads.set(front: "com.apple.Safari", answers: ["com.apple.finder": []], selected: "  \n") }
        let cases: [(name: String, set: () -> Void, words: [String], asksNoScript: Bool, readsNoText: Bool)] = [
            ("a tab of a browser that is not running", { self.reads.set(front: "com.apple.TextEdit", access: ["com.apple.Safari": .unknown]) }, ["browser", "tab", "com.apple.Safari"], true, false),
            ("the selection of Finder with nothing selected", { self.reads.set(front: "com.apple.finder", answers: ["com.apple.finder": []], selected: "name.txt") }, ["selection", "read", "com.apple.finder"], false, true),
            ("the selection of an app that is not running", { self.reads.set(front: "com.apple.Notes", selected: "words") }, ["selection", "read", "com.apple.TextEdit"], false, false),
            ("the front app when no app is in front", { self.reads.set() }, ["front", "app"], false, false),
            ("a tab with no page", blank, ["browser", "tab", "com.apple.Safari"], false, false),
            ("Finder with no file", blank, ["selection", "read", "com.apple.finder"], false, false),
            ("a blank selection", blank, ["selection", "read", "com.apple.Safari"], false, false)
        ]

        for test in cases {
            test.set()
            let scripts = reads.scripts.count
            let asks = reads.asks.count

            let answer = try await call(test.words)

            XCTAssertEqual([answer.output, answer.errors], ["", ""], test.name)
            XCTAssertEqual(answer.code, 0, test.name)
            if test.asksNoScript { XCTAssertEqual(reads.scripts.count, scripts, test.name) }
            if test.readsNoText { XCTAssertFalse(reads.asks.dropFirst(asks).contains { $0.hasPrefix("accessibility") }, test.name) }
        }
    }

    func testAReadThatIsNotAllowedFailsWithALineThatSaysWhereToAllowIt() async throws {
        reads.set(front: "com.apple.Safari", access: ["com.apple.Safari": .denied, "com.apple.finder": .denied], grant: .unasked, trust: .unasked)

        let answers = [try await call(["browser", "tab", "com.apple.Safari"]), try await call(["browser", "tabs", "com.apple.Safari"]), try await call(["selection", "read", "com.apple.finder"]), try await call(["selection", "read", "com.apple.Safari"])]

        XCTAssertEqual(answers.map(\.code), [1, 1, 1, 1])
        XCTAssertEqual(answers.map(\.errors), [
            "Openspot can't read Safari. Allow it in Openspot's settings.\n",
            "Openspot can't read Safari. Allow it in Openspot's settings.\n",
            "Openspot can't read Finder. Allow it in Openspot's settings.\n",
            "Openspot can't read the selected text. Allow it in Openspot's settings.\n"
        ])
        XCTAssertEqual(answers.map(\.output), [MacAccess.automation, .automation, .automation, .accessibility].map { "link=\($0.pane?.absoluteString ?? "")\n" })
        XCTAssertEqual(reads.scripts, [])
    }

    func testAReadOfAShowNeverAsksAndAPersonsRunOrTheTerminalMayAsk() async throws {
        reads.set(front: "com.apple.Safari", access: ["com.apple.Safari": .unasked], trust: .unasked, answers: ["com.apple.Safari": ["https://a.com/", "A"]], selected: "word")

        let show = try await call(["browser", "tab", "com.apple.Safari"], from: spot(), reason: "openspot.panel.open")
        let shownTabs = try await call(["browser", "tabs", "com.apple.Safari"], from: spot(), reason: "openspot.panel.open")
        let shownSelection = try await call(["selection", "read", "com.apple.Safari"], from: spot(), reason: "openspot.panel.open")
        let press = try await call(["browser", "tab", "com.apple.Safari"], from: spot())
        let terminal = try await call(["selection", "read", "com.apple.Safari"])

        XCTAssertEqual([show.code, shownTabs.code, shownSelection.code], [1, 1, 1])
        XCTAssertEqual(show.errors, "Openspot can't read Safari. Allow it in Openspot's settings.\n")
        XCTAssertEqual([press.code, terminal.code], [0, 0], press.errors + terminal.errors)
        XCTAssertEqual(reads.asks, ["com.apple.Safari false", "com.apple.Safari false", "accessibility false", "com.apple.Safari true", "accessibility true"])
    }

    func testASpotWithoutReadInItsUsesIsRefused() async throws {
        reads.set(front: "com.apple.Notes", selected: "words")

        let refused = try await call(["selection", "read", "com.apple.Notes"], from: spot(uses: [.screen]))
        let allowed = try await call(["selection", "read", "com.apple.Notes"], from: spot())

        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors, "Openspot stopped Reader, because it read what the person works on without `context` in the `uses` of its spot.toml.\nAdd it there, or run `openspot spot allow reader context`.\n")
        XCTAssertEqual(allowed.output, "text=words\napp=com.apple.Notes\n")
    }

    func testAccessPrintsARecordForEachReaderAndNeverAsks() async throws {
        reads.set(installed: ["com.apple.Safari", "com.google.Chrome"], access: ["com.apple.Safari": .allowed, "com.google.Chrome": .unknown, "com.apple.finder": .unasked], trust: .unasked)

        let answer = try await call(["access", "list"])

        XCTAssertTrue(answer.output.hasSuffix("""

        app=com.apple.Safari
        path=/Applications/Safari.app
        access=allowed

        app=com.google.Chrome
        path=/Applications/Chrome.app
        access=unknown

        app=com.apple.finder
        path=/Applications/Finder.app
        access=unasked

        app=accessibility
        access=unasked

        """), answer.output)
        XCTAssertFalse(reads.asks.contains { $0.hasSuffix("true") }, reads.asks.joined(separator: ", "))
    }

    func testAskAsksForOneAppOrAccessibilityInAPersonsRunAndFailsInAShow() async throws {
        reads.set(installed: ["com.apple.Safari", "com.google.Chrome"], access: ["com.google.Chrome": .unasked], trust: .unasked)

        let shown = try await call(["access", "ask", "com.google.Chrome"], from: spot(), reason: "openspot.sheet.open")
        let press = try await call(["access", "ask", "com.google.Chrome"], from: spot())
        let trust = try await call(["access", "ask", "accessibility"], from: spot())

        XCTAssertEqual(shown.code, 1)
        XCTAssertEqual(press.output, "app=com.google.Chrome\npath=/Applications/Chrome.app\naccess=allowed\n")
        XCTAssertEqual(trust.output, "app=accessibility\naccess=allowed\n")
        XCTAssertEqual(reads.asks, ["com.google.Chrome true", "accessibility true"])
    }

    func testEachReadNeedsTheAppAndNamesItsUse() {
        for words in [["browser", "tab", "com.apple.Safari"], ["browser", "tabs", "com.apple.Safari"], ["selection", "read", "com.apple.finder"], ["selection", "read", "com.apple.Notes"], ["front", "app"], ["access", "list"], ["access", "ask", "accessibility"]] {
            XCTAssertEqual(SpotUseCall(arguments: words, of: "reader")?.use, .context, words.joined(separator: " "))
            XCTAssertTrue(CommandKind.needsApp(words), words.joined(separator: " "))
        }
        XCTAssertTrue(CommandLineCall(arguments: ["read", "tab"])?.value is CallFault)
        XCTAssertTrue(CommandLineCall(arguments: ["window", "selection"])?.value is CallFault)
        XCTAssertTrue(CommandLineCall(arguments: ["window", "app"])?.value is CallFault)
        XCTAssertTrue(CommandLineCall(arguments: ["selection", "read"])?.value is CallFault)
        XCTAssertTrue(CommandLineCall(arguments: ["finder", "selection"])?.value is CallFault)
        XCTAssertTrue(CommandLineCall(arguments: ["text", "selected", "com.apple.Notes"])?.value is CallFault)
    }

    func testCloseClosesTheFrontTabOfABrowserOnlyWhileItShowsThePage() async throws {
        reads.set(answers: ["com.apple.Safari": ["true"]])

        let closed = try await call(["browser", "close", "com.apple.Safari", "--url", "https://a.com/\"x"], from: spot(uses: [.open]))

        XCTAssertEqual(closed.output, "closed=true\n", closed.errors)
        XCTAssertTrue(reads.scripts[0].contains("current tab of front window"), reads.scripts[0])
        XCTAssertTrue(reads.scripts[0].contains(#"is not "https://a.com/\"x""#), reads.scripts[0])
        XCTAssertTrue(reads.scripts[0].contains("close front_tab"), reads.scripts[0])
    }

    func testCloseOfAnAppThatIsNoBrowserSaysWhichOnesItReads() async throws {
        let refused = try await call(["browser", "close", "com.apple.TextEdit"], from: spot(uses: [.open]))

        XCTAssertEqual(refused.code, 1)
        XCTAssertTrue(refused.errors.hasPrefix("Openspot can't read the tabs of com.apple.TextEdit."), refused.errors)
        XCTAssertEqual(reads.scripts, [])
    }

    func testOpenOpensAPageInTheBrowserGivenOrInTheDefaultOne() async throws {
        reads.set(installed: ["com.google.Chrome"], access: ["com.google.Chrome": .unknown])

        let named = try await call(["browser", "open", "https://a.com/", "--app", "com.google.Chrome"], from: spot(uses: [.open]))
        let plain = try await call(["browser", "open", "https://b.com/"], from: spot(uses: [.open]))

        XCTAssertEqual([named.code, plain.code], [0, 0], named.errors + plain.errors)
        XCTAssertEqual(reads.scripts, [])
        XCTAssertEqual(reads.opened, ["https://a.com/ in com.google.Chrome", "https://b.com/"])
    }

    func testOpenInABrowserThatCannotOpenSaysWhy() async throws {
        let refused = try await call(["browser", "open", "https://a.com/", "--app", "com.google.Chrome"], from: spot(uses: [.open]))

        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors.trimmingCharacters(in: .newlines), "Openspot cannot open https://a.com/ in Google Chrome. It is not on this Mac.")
    }

    func testOpenOfALinkThatNoAppTakesFailsAndNamesIt() async throws {
        let refused = try await call(["browser", "open", "unknown://b"], from: spot(uses: [.open]))

        XCTAssertEqual(refused.code, 1)
        XCTAssertEqual(refused.errors.trimmingCharacters(in: .newlines), "Openspot cannot open unknown://b. No app on this Mac opens it.")
    }

    func testOpenNeedsTheUseOpenInASpotThatReadsAndCloseCannotRunInAShow() async throws {
        let unused = try await call(["browser", "open", "https://a.com/"], from: spot(uses: [.context]))
        let shown = try await call(["browser", "close", "com.apple.Safari"], from: spot(uses: [.open]), reason: "show")

        XCTAssertNotEqual(unused.code, 0)
        XCTAssertTrue(unused.errors.contains("`open`"), unused.errors)
        XCTAssertNotEqual(shown.code, 0)
        XCTAssertTrue(shown.errors.contains("cannot run in a show"), shown.errors)
        XCTAssertEqual(reads.scripts, [])
    }

    func testReadingAnotherSpotsTimelineNeedsSpotsAsReadingItsSettingsDoes() {
        let uses = [["timeline", "list"], ["timeline", "list", "--spot", "clipboard"], ["timeline", "list", "--all"], ["setting", "get", "--spot", "clipboard", "history"]].map { SpotUseCall(arguments: $0, of: "reader")?.use }

        XCTAssertEqual(uses, [.timeline, .spots, .spots, .spots])
        XCTAssertEqual(SpotUse.spots.needs, [])
        XCTAssertEqual(SpotUse.spots.mayNeed, [])
    }
}
