import XCTest
@testable import OpenspotCore

@MainActor
final class SourceSpotTests: AttachmentCase {
    private let tab = ActionKey(name: "tab")
    private let reads = FakeReads()
    private let board = FakeClipboard()

    override func setUp() async throws {
        try await super.setUp()
        var environment = TestEnvironment.values
        environment["PATH"] = client.deletingLastPathComponent().path + ":" + (environment["PATH"] ?? "/usr/bin:/bin")
        model.quit()
        model = SpotsModel(host: host, files: model.files, runs: SpotRuns(environment: environment, stopPause: stopPause, timeline: model.files.timeline))
        host.model = model
        model.runs.api = CommandAPI(mac: Mac(clipboard: board, reads: reads), places: model.files, app: ModelApp(model: model), runs: model.runs)
        model.runs.listen(to: board)
        try taker(takes: "'url', 'text', '*'")
    }

    private func copy(_ name: String) throws {
        let source = try XCTUnwrap(Repo.spotFolders.map { Repo.root.appendingPathComponent("\($0)/\(name).spot") }.first { FileManager.default.fileExists(atPath: $0.path) })
        try FileManager.default.copyItem(at: source, to: spots.appendingPathComponent("\(name).spot"))
    }

    private func state(of id: String) -> AttachmentChip.State? {
        chips.first { $0.spot == id }?.state
    }

    func testBrowserTabReadsTheFrontTabOfTheAppInFrontWhenTabPicksIt() async throws {
        try copy("browser-tab")
        reads.set(answers: ["com.apple.Safari": ["https://a.com/", "A page"]])
        await open()
        XCTAssertEqual(state(of: "browser-tab"), .unread)

        XCTAssertTrue(model.handleKey(tab))

        try await wait("the tab") { self.chips.first?.value != nil }
        XCTAssertEqual(state(of: "browser-tab"), .ready(Thing(url: "https://a.com/", title: "A page", app: "com.apple.Safari")))
    }

    func testBrowserTabOffersAllowWhenTheReadIsRefused() async throws {
        try copy("browser-tab")
        reads.set(front: "com.apple.Safari", access: ["com.apple.Safari": .unasked])
        await open()

        XCTAssertTrue(model.handleKey(tab))

        try await wait("the refusal") { self.state(of: "browser-tab") == .failed(Failure("Openspot can't read Safari. Allow it in Openspot's settings.", fix: MacAccess.automation.pane.map(Fix.url))) }
        XCTAssertEqual(host.notes, [])
        XCTAssertEqual(reads.asks, ["com.apple.Safari false"])
    }

    func testSelectionAddsTheFilesSelectedInFinderWhenThePanelOpens() async throws {
        try copy("selection")
        let file = path("a.txt")
        FileManager.default.createFile(atPath: file, contents: Data())
        host.frontApp = FrontApp(bundleID: "com.apple.finder")
        reads.set(front: "com.apple.finder", answers: ["com.apple.finder": [file]])

        await open()

        try await wait("the files") { self.state(of: "selection") != nil }
        XCTAssertEqual(chips.first?.value?.payload, .files(FileKinds.Disk().read([file])))
        XCTAssertEqual(chips.first?.value?.app, "com.apple.finder")
        XCTAssertNil(chips.first?.value?.title)
    }

    func testSelectionAddsAChipForEachFileSelectedInFinder() async throws {
        try copy("selection")
        let files = [path("a.txt"), path("b.txt")]
        files.forEach { FileManager.default.createFile(atPath: $0, contents: Data()) }
        host.frontApp = FrontApp(bundleID: "com.apple.finder")
        reads.set(front: "com.apple.finder", answers: ["com.apple.finder": files])

        await open()

        try await wait("a chip for each file") { self.chips.count == 2 }
        XCTAssertEqual(chips.compactMap(\.value?.texts).sorted { $0.first ?? "" < $1.first ?? "" }, files.map { [$0] })
        XCTAssertEqual(chips.map(\.value?.app), ["com.apple.finder", "com.apple.finder"])
    }

    func testSelectionAddsMoreFilesThanTheChipsShowAsOneChip() async throws {
        try copy("selection")
        let files = (1...7).map { path("\($0).txt") }
        files.forEach { FileManager.default.createFile(atPath: $0, contents: Data()) }
        host.frontApp = FrontApp(bundleID: "com.apple.finder")
        reads.set(front: "com.apple.finder", answers: ["com.apple.finder": files])

        await open()

        try await wait("one chip of all the files") { self.chips.first?.value != nil }
        XCTAssertEqual(chips.count, 1)
        XCTAssertEqual(chips.first?.value?.texts, files)
    }

    func testSelectionAddsTheSelectedTextWhenThePanelOpens() async throws {
        try copy("selection")
        reads.set(front: "com.apple.Safari", selected: "two words")

        await open()

        try await wait("the selection") { self.state(of: "selection") != nil }
        XCTAssertEqual(state(of: "selection"), .ready(Thing(text: "two words", title: "Selected text", app: "com.apple.Safari")))
    }

    func testSelectionShowsAFailedChipWhenOpenspotMayNotReadTheSelectedText() async throws {
        try copy("selection")
        reads.set(front: "com.apple.Safari", trust: .unasked, selected: "two words")

        await open()

        try await wait("the refusal") { self.state(of: "selection") == .failed(Failure("Openspot can't read the selected text. Allow it in Openspot's settings.", fix: MacAccess.accessibility.pane.map(Fix.url))) }
        XCTAssertEqual(host.notes, [])
    }

    func testSelectionAddsNothingWhenNothingIsSelectedInFinder() async throws {
        try await addsNothing(over: "com.apple.finder")
    }

    func testSelectionAddsNothingWhenNothingIsSelectedInAnotherApp() async throws {
        try await addsNothing(over: "com.apple.Safari")
    }

    private func addsNothing(over app: String) async throws {
        try copy("selection")
        try witness()
        host.frontApp = FrontApp(bundleID: app)
        reads.set(front: app, answers: ["com.apple.finder": []])

        await open()
        try await wait("the end of the read") { self.model.runsByID["selection"]?.isShowing == false && self.log("witness-log").count == 1 }

        XCTAssertEqual(chips, [])
        XCTAssertEqual(host.notes, [])
    }

    func testClipboardAddsACopiedLinkAsALink() async throws {
        try copy("clipboard")
        board.copy("https://a.com/x\n")

        await open()

        try await wait("the copy") { self.state(of: "clipboard") != nil }
        XCTAssertEqual(state(of: "clipboard"), .ready(Thing(url: "https://a.com/x")))
    }

    func testClipboardAddsOtherWordsAsCopiedText() async throws {
        try copy("clipboard")
        board.copy("see https://a.com/x")

        await open()

        try await wait("the copy") { self.state(of: "clipboard") != nil }
        XCTAssertEqual(state(of: "clipboard"), .ready(Thing(text: "see https://a.com/x", title: "Copied text")))
    }

    func testClipboardAddsCopiedFilesAsFiles() async throws {
        try copy("clipboard")
        let file = path("a.txt")
        FileManager.default.createFile(atPath: file, contents: Data())
        board.copy(files: [URL(fileURLWithPath: file)])

        await open()

        try await wait("the copy") { self.state(of: "clipboard") != nil }
        XCTAssertEqual(chips.first?.value?.payload, .files(FileKinds.Disk().read([file])))
    }

    func testClipboardAddsNothingWhenTheClipboardHoldsNoText() async throws {
        try copy("clipboard")
        try witness()
        board.copy("  \n")

        await open()
        try await wait("the end of the read") { self.model.runsByID["clipboard"]?.isShowing == false && self.log("witness-log").count == 1 }

        XCTAssertEqual(chips, [])
    }

    private func kept() -> [String] {
        (model.runs.timeline.list(Timeline.Query(spots: ["clipboard"]), at: Date()) ?? []).map(\.value)
    }

    func testClipboardKeepsEachCopyInTheTimelineWhileThePanelIsClosed() async throws {
        try copy("clipboard")
        await model.reload()

        board.copy("https://a.com/x\n")
        try await wait("the kept link") { self.kept() == ["https://a.com/x"] }
        board.copy("two\nlines")

        try await wait("the kept text") { self.kept() == ["two\nlines", "https://a.com/x"] }
        XCTAssertFalse(model.isShown)
    }

    func testClipboardKeepsNoPassword() async throws {
        try copy("clipboard")
        try witness()
        await model.reload()

        board.copy(concealed: "hunter2")
        board.copy("after")

        try await wait("the kept text") { self.kept() == ["after"] }
    }

    func testClipboardKeepsNothingWithKeepHistoryOff() async throws {
        try copy("clipboard")
        model.runs.take(settings: [KeptSetting(spot: "clipboard", key: "history", value: "false")])
        await model.reload()

        board.copy("secret")
        try await wait("the seen copy") { self.model.runs.copyWatch.seen?.count == self.board.count() }
        try await wait("the end of the run") { self.model.runsByID["clipboard"]?.calls.isEmpty == true }
        model.runs.take(settings: [KeptSetting(spot: "clipboard", key: "history", value: "true")])
        board.copy("after")

        try await wait("the kept text") { self.kept() == ["after"] }
    }
}
