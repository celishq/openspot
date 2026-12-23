import XCTest
@testable import OpenspotCore

@MainActor
final class OpenCallTests: XCTestCase {
    private var folder: URL!
    private var runs: SpotRuns!
    private var opened: Kept!

    private final class Kept: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [String] = []

        var all: [String] { lock.withLock { kept } }

        func keep(_ word: String) {
            lock.withLock { kept.append(word) }
        }
    }

    override func setUp() async throws {
        folder = try temporaryFolder()
        runs = SpotRuns()
        opened = Kept()
    }

    private func spot(_ toml: String) throws -> Spot {
        let url = folder.appendingPathComponent("probe.spot/probe.sh")
        try "#!/bin/sh\n".writeScript(to: url, toml: "main = 'probe.sh'\ntitle = 'Probe'\n\(toml)")
        return try XCTUnwrap(SpotFile(file: url, id: "probe")?.spots.first)
    }

    private func answer(_ arguments: [String], from spot: Spot?, handler: String = "press", isByPerson: Bool = true, clipboard: FakeClipboard? = nil) async throws -> CommandAnswer {
        let opened = opened!
        let mac = Mac(
            clipboard: clipboard,
            openFiles: { urls in urls.forEach { opened.keep($0.isFileURL ? $0.path : $0.absoluteString) } },
            revealFiles: { urls in urls.forEach { opened.keep("reveal \($0.path)") } }
        )
        let api = CommandAPI(mac: mac, places: .test(["OPENSPOT_CONFIG": folder.path]), runs: runs)
        let caller = spot.map { runs.callers.issue(for: $0) }
        caller?.attach(nil, as: SpotCaller.Request(isByPerson: isByPerson, message: Message(handler)))
        let request = CommandRequest(arguments: arguments, folder: folder.path, caller: caller)
        return try await XCTUnwrap(api.work(for: request))()
    }

    func testASpotThatReadsNothingOpensFilesAndLinksWithNoUse() async throws {
        let file = folder.appendingPathComponent("a.txt")
        try "a".write(to: file, atomically: true, encoding: .utf8)
        let plain = try spot("")

        let first = try await answer(["open", file.path], from: plain)
        let link = try await answer(["open", "shortcuts://open-shortcut?name=A"], from: plain)
        let shown = try await answer(["open", "--reveal", file.path], from: plain)

        XCTAssertEqual([first.code, link.code, shown.code], [0, 0, 0], first.errors + link.errors + shown.errors)
        XCTAssertEqual(opened.all, [file.path, "shortcuts://open-shortcut?name=A", "reveal \(file.path)"])
    }

    func testASpotThatReadsYourThingsOpensFilesButALinkOnlyWithTheUse() async throws {
        let file = folder.appendingPathComponent("a.txt")
        try "a".write(to: file, atomically: true, encoding: .utf8)
        let reads = try spot("uses = { calendar = 'Reads.' }")

        let first = try await answer(["open", file.path, "x-apple.systempreferences:com.apple.Localization-Settings.extension"], from: reads)
        let link = try await answer(["open", "https://example.com/?secret=1"], from: reads)
        let old = try await answer(["file", "open", "https://example.com/?secret=1"], from: reads)
        let named = try await answer(["open", "https://example.com/"], from: try spot("uses = { calendar = 'Reads.', open = 'Opens.' }"))

        XCTAssertEqual([first.code, named.code], [0, 0], first.errors + named.errors)
        XCTAssertNotEqual(link.code, 0)
        XCTAssertNotEqual(old.code, 0)
        XCTAssertTrue(link.errors.contains("`open`"), link.errors)
        XCTAssertEqual(opened.all, [file.path, "x-apple.systempreferences:com.apple.Localization-Settings.extension", "https://example.com/"])
    }

    func testTheOldNameOfTheUseStillLoadsAndStillClosesATab() throws {
        let old = try spot("uses = { calendar = 'Reads.', browser = 'Opens.' }")
        let listed = try spot("[uses.browser]\n\"github.com\" = \"Opens.\"")

        XCTAssertEqual(old.uses, [.calendar, .open])
        XCTAssertEqual(old.reasons[.open], "Opens.")
        XCTAssertNil(listed.pageRefusal("https://github.com/a"))
        XCTAssertNotNil(listed.pageRefusal("https://evil.example"))
        XCTAssertTrue(old.grants(try XCTUnwrap(SpotUseCall(arguments: ["browser", "close", "com.apple.Safari"], of: "probe"))))
        XCTAssertFalse(old.grants(try XCTUnwrap(SpotUseCall(arguments: ["apps", "quit", "com.apple.Safari"], of: "probe"))))
        XCTAssertEqual(try JSONDecoder().decode([SpotUse].self, from: Data(#"["browser","calendar"]"#.utf8)), [.open, .calendar])
    }

    func testAnActionThatNamesTheClipboardGetsItOnlyAtYourPress() async throws {
        let board = FakeClipboard(text: "copied")
        let hands = try spot("[actions.clipboard]\ntitle = 'Run with clipboard'\nuses = { clipboard-read = 'Hands it over.' }\n[actions.other]\n")

        let pressed = try await answer(["clipboard", "read"], from: hands, handler: "clipboard", clipboard: board)
        let alone = try await answer(["clipboard", "read"], from: hands, handler: "clipboard", isByPerson: false, clipboard: board)
        let other = try await answer(["clipboard", "read"], from: hands, handler: "other", clipboard: board)

        XCTAssertEqual(pressed.output, "copied", pressed.errors)
        XCTAssertNotEqual(alone.code, 0)
        XCTAssertNotEqual(other.code, 0)
        XCTAssertEqual(other.errors, "Probe gets your clipboard only when you press Run with clipboard.\n")
        XCTAssertEqual(SpotReach(spot: hands).level, .seesWhatYouGive)
        XCTAssertEqual(SpotReach(spot: try spot("uses = { clipboard-read = 'Reads.' }")).level, .staysOnYourMac)
    }

    func testTheOpenOfASpotTakesTheWordsOfTheMacCommand() async throws {
        let tools = folder.appendingPathComponent("tools")
        try "#!/bin/sh\nprintf '%s\\n' \"$@\" > '\(folder.path)/words'\n".writeScript(to: tools.appendingPathComponent("openspot"))
        let open = Repo.root.appendingPathComponent("app/Shell/spot-bin/open")
        let environment = ["PATH": "\(tools.path):/usr/bin:/bin"]

        let shown = try open.run(["-R", "/tmp/a b.txt"], environment: environment, input: "")
        XCTAssertEqual(shown.code, 0, shown.errors)
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("words"), encoding: .utf8), "open\n--reveal\n/tmp/a b.txt\n")

        let link = try open.run(["https://a.com/?b=c d"], environment: environment, input: "")
        XCTAssertEqual(link.code, 0, link.errors)
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("words"), encoding: .utf8), "open\nhttps://a.com/?b=c d\n")

        let app = try open.run(["-a", "Safari"], environment: environment, input: "")
        XCTAssertEqual(app.code, 2)
        XCTAssertTrue(app.errors.contains("Add open to its uses"), app.errors)
    }

    func testARefusedLinkOfASpotYouAddedOffersToAllowIt() throws {
        var added = try spot("uses = { calendar = 'Reads.' }")
        let call = try XCTUnwrap(SpotUseCall(name: "open", rule: CallRule(use: .open, used: "opened a link")))
        XCTAssertNil(UseRefusal(spot: added, call: call).fix)

        added.isAdded = true

        let refusal = UseRefusal(spot: added, call: call)
        XCTAssertEqual(refusal.toast, "Probe wants to open links. Click to allow it.")
        XCTAssertEqual(refusal.fix, .allow("probe", .open))
    }
}
