import XCTest
@testable import OpenspotCore

@MainActor
final class SourceSpotTests: AttachmentCase {
    private let tab = ActionKey(name: "tab")
    private let reads = FakeReads()
    private let board = FakeClipboard()

    override func runs(files: AppPlaces) -> SpotRuns {
        var environment = runEnvironment
        environment["PATH"] = client.deletingLastPathComponent().path + ":" + (environment["PATH"] ?? "/usr/bin:/bin")
        return SpotRuns(environment: environment, stopPause: stopPause, timeline: files.timeline)
    }

    override func setUp() async throws {
        try await super.setUp()
        takeCalls(mac: Mac(clipboard: board, apps: reads, reads: reads))
        model.runs.listen(to: board)
        try taker(takes: "'url', 'text', '*'")
    }

    private func copy(_ name: String) throws {
        let source = try XCTUnwrap(Repo.spotFolders.map { Repo.root.appendingPathComponent("\($0)/\(name).spot") }.first { FileManager.default.fileExists(atPath: $0.path) })
        try FileManager.default.copyItem(at: source, to: spots.appendingPathComponent("\(name).spot"))
        let config = ConfigFile(url: configFolder.appendingPathComponent("config.toml"))
        try FileManager.default.createDirectory(at: configFolder, withIntermediateDirectories: true)
        try config.change { $0.set(setting: "enabled", of: name, to: "true") }
    }

    private func state(of id: String) -> AttachmentChip.State? {
        chips.first { $0.spot == id }?.state
    }

    private func pick(over app: String) async throws {
        try copy("active-app")
        host.frontApp = MacApp(id: app, pid: 1)
        await openPanel()
        XCTAssertEqual(state(of: "active-app"), .unread)
        XCTAssertEqual([reads.scripts, reads.asks], [[], []])
        XCTAssertEqual(board.copies, 0)
        XCTAssertTrue(model.handleKey(tab))
    }

    func testActiveAppReadsNothingWhenThePanelOpensAndTheSelectedTextWhenTabPicksIt() async throws {
        reads.set(front: "com.apple.Safari", answers: ["com.apple.Safari": ["https://a.com/", "A page"]], selected: "two words")

        try await pick(over: "com.apple.Safari")

        try await wait("the selection") { self.chips.first?.value != nil }
        XCTAssertEqual(state(of: "active-app"), .ready(Thing(text: "two words", title: "Selected text", app: "com.apple.Safari")))
    }

    func testActiveAppReadsTheFrontTabWhenNothingIsSelectedInABrowser() async throws {
        reads.set(front: "com.apple.Safari", answers: ["com.apple.Safari": ["https://a.com/", "A page"]], canCopy: false)

        try await pick(over: "com.apple.Safari")

        try await wait("the tab") { self.chips.first?.value != nil }
        XCTAssertEqual(state(of: "active-app"), .ready(Thing(url: "https://a.com/", title: "A page", app: "com.apple.Safari")))
        XCTAssertEqual(board.copies, 0)
    }

    func testActiveAppHandsOnWhatTheTabSaysOfItself() async throws {
        reads.set(front: "com.apple.Safari", answers: ["com.apple.Safari": ["https://a.com/", "A page", "<meta name=description content='What it is'><meta property=og:site_name content=Site>"]], canCopy: false)

        try await pick(over: "com.apple.Safari")

        try await wait("the tab") { self.chips.first?.value != nil }
        XCTAssertEqual(state(of: "active-app"), .ready(Thing(.url("https://a.com/"), title: "A page", app: "com.apple.Safari", page: LinkPage(site: "Site", description: "What it is"))))
    }

    func testActiveAppOffersAllowWhenTheBrowserMayNotBeRead() async throws {
        reads.set(front: "com.apple.Safari", access: ["com.apple.Safari": .unasked], canCopy: false)

        try await pick(over: "com.apple.Safari")

        try await wait("the refusal") { self.state(of: "active-app") == .failed(Failure("Openspot can't read Safari. Allow it in Openspot's settings.", fix: MacAccess.automation.pane.map(Fix.url))) }
        XCTAssertEqual(host.notes, [])
    }

    func testActiveAppOffersAllowWhenTheSelectedTextMayNotBeRead() async throws {
        reads.set(front: "com.apple.Notes", trust: .unasked, selected: "two words")

        try await pick(over: "com.apple.Notes")

        try await wait("the refusal") { self.state(of: "active-app") == .failed(Failure("Openspot can't read the selected text. Allow it in Openspot's settings.", fix: MacAccess.accessibility.pane.map(Fix.url))) }
    }

    func testActiveAppAddsNothingAndNoFailureWhenNothingIsSelectedInAnAppThatIsNoBrowser() async throws {
        reads.set(front: "com.apple.Notes", canCopy: false)

        try await pick(over: "com.apple.Notes")

        try await wait("the end of the read") { self.model.runsByID["active-app"]?.calls.isEmpty == true && self.state(of: "active-app") != .unread }
        XCTAssertNil(chips.first?.value)
        if case .failed = state(of: "active-app") { XCTFail("\(String(describing: state(of: "active-app")))") }
    }

    func testActiveAppAddsAChipForEachFileSelectedInFinder() async throws {
        let files = [path("a.txt"), path("b.txt")]
        files.forEach { FileManager.default.createFile(atPath: $0, contents: Data()) }
        reads.set(front: "com.apple.finder", answers: ["com.apple.finder": files])

        try await pick(over: "com.apple.finder")

        try await wait("a chip for each file") { self.chips.filter { $0.value != nil }.count == 2 }
        XCTAssertEqual(chips.compactMap(\.value?.texts).sorted { $0.first ?? "" < $1.first ?? "" }, files.map { [$0] })
    }

    func testActiveAppAddsMoreFilesThanTheChipsShowAsOneChip() async throws {
        let files = (1...7).map { path("\($0).txt") }
        files.forEach { FileManager.default.createFile(atPath: $0, contents: Data()) }
        reads.set(front: "com.apple.finder", answers: ["com.apple.finder": files])

        try await pick(over: "com.apple.finder")

        try await wait("one chip of all the files") { self.chips.first?.value != nil }
        XCTAssertEqual(chips.compactMap(\.value).count, 1)
        XCTAssertEqual(chips.first?.value?.texts, files)
    }

    func testClipboardAddsACopiedLinkAsALink() async throws {
        try copy("clipboard")
        board.copy("https://a.com/x\n")

        await openPanel()

        try await wait("the copy") { self.state(of: "clipboard") != nil }
        XCTAssertEqual(state(of: "clipboard"), .ready(Thing(url: "https://a.com/x")))
    }

    func testClipboardAddsOtherWordsAsCopiedText() async throws {
        try copy("clipboard")
        board.copy("see https://a.com/x")

        await openPanel()

        try await wait("the copy") { self.state(of: "clipboard") != nil }
        XCTAssertEqual(state(of: "clipboard"), .ready(Thing(text: "see https://a.com/x", title: "Copied text")))
    }

    func testClipboardAddsCopiedFilesAsFiles() async throws {
        try copy("clipboard")
        let file = path("a.txt")
        FileManager.default.createFile(atPath: file, contents: Data())
        board.copy(files: [URL(fileURLWithPath: file)])

        await openPanel()

        try await wait("the copy") { self.state(of: "clipboard") != nil }
        XCTAssertEqual(chips.first?.value?.payload, .files(FileKinds.Disk().read([file])))
    }

    func testClipboardAddsNothingWhenTheClipboardHoldsNoText() async throws {
        try copy("clipboard")
        try witness()
        board.copy("  \n")

        await openPanel()
        try await wait("the end of the read") { self.model.runsByID["clipboard"]?.isShowing == false && self.log("witness-log").count == 1 }

        XCTAssertEqual(chips, [])
    }
}
