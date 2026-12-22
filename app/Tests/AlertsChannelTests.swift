import XCTest
@testable import OpenspotCore

final class AlertsChannelTests: PanelCase {
    private let api = "https://\(UUID().uuidString.lowercased()).example.com"
    private let clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    override var defaultConfig: URL? {
        Repo.root.appendingPathComponent("app/defaults.toml")
    }

    override func setUpFolder() throws {
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("core/alerts.spot"), to: core.appendingPathComponent("alerts.spot"))
    }

    override func setUp() async throws {
        try await super.setUp()
        try model.files.account.keep(try DemoAccount.alice.key())
        model.runs.fetch = Fetch(configuration: FakeWeb.configuration, wait: 30, api: api)
        takeCalls()
        await model.reload()
    }

    private func serve(_ path: String, _ status: Int = 200, body: String = "") {
        FakeWeb.answers.withLock { $0[api + path] = .init(status: status, body: Data(body.utf8), headers: [:]) }
    }

    private func asked(_ path: String) -> [URLRequest] {
        FakeWeb.asked.withLock { $0.filter { $0.url?.absoluteString == api + path } }
    }

    private func body(of request: URLRequest) -> String {
        guard let stream = request.httpBodyStream else { return String(decoding: request.httpBody ?? Data(), as: UTF8.self) }
        stream.open()
        defer { stream.close() }
        var bytes = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while case let count = stream.read(&chunk, maxLength: chunk.count), count > 0 { bytes.append(contentsOf: chunk.prefix(count)) }
        return String(decoding: bytes, as: UTF8.self)
    }

    private func due(in seconds: TimeInterval) -> String {
        Date().addingTimeInterval(seconds).formatted(.iso8601)
    }

    private func deploy(_ key: String = "k1", version: Int = 1, title: String = "Promote build 412?", in seconds: TimeInterval = 600) -> String {
        "\nitem=\(key)\nversion=\(version)\ntitle=\(title)\ndetail=14 commits\napprove=Promote\nreject=Cancel\ndue=\(due(in: seconds))\n"
    }

    private func haveChannels(_ channels: [(id: String, name: String)] = [("c1", "CI")]) throws {
        let data = configFolder.appendingPathComponent("data/alerts", isDirectory: true)
        try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
        let list = channels.map { "{\"id\":\"\($0.id)\",\"name\":\"\($0.name)\",\"notify\":false}" }.joined(separator: ",")
        try Data("[\(list)]".utf8).write(to: data.appendingPathComponent("channels.json"))
        for channel in channels { serve("/alerts/channels/\(channel.id)", body: "frame=\n") }
    }

    private var run: SpotRun? {
        model.runsByID["alerts"]
    }

    private func alerts(_ words: [String]) async throws -> CommandAnswer {
        let api = try XCTUnwrap(model.runs.api)
        let request = CommandRequest(arguments: ["spot", "run", "alerts"] + words, folder: folder.path)
        let parsed = api.admit(try XCTUnwrap(api.call(of: request)), request: request)
        let work = try XCTUnwrap(api.work(for: parsed, request: request))
        return await work()
    }

    private func readTimers() -> [SpotTimer] {
        model.runs.timers(of: "alerts").filter { $0.action == "read" }
    }

    private func tick() async throws {
        clock.advance(by: 61)
        let time = clock.time
        try await wait("the run of the clock") { self.run?.shownAnswer?.time == time }
    }

    private func pages() -> [String] {
        run?.state.face.stack?.pages ?? []
    }

    private func openPanel() async throws {
        clock.advance(by: 6)
        model.isShown = true
        model.panelWillShow()
        try await wait("the alerts card") { self.run?.shownAnswer?.time != nil }
    }

    private func select() async throws {
        try await wait("a page") { !self.pages().isEmpty && self.model.visible.contains { $0.id == "alerts" } && self.model.placements.contains { self.model.visible.indices.contains($0.index) && self.model.visible[$0.index].id == "alerts" } }
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "alerts" }))
    }

    func testWithNoChannelTheSpotAsksTheServerNothing() async throws {
        serve("/alerts/channels/c1", body: "frame=\n" + deploy())

        try await openPanel()
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }

        XCTAssertTrue(asked("/alerts/channels/c1").isEmpty)
        XCTAssertEqual(pages(), [])
    }

    func testAnOpenOfThePanelReadsEachChannelSignedAndShowsItsAlertsUnderItsName() async throws {
        try haveChannels()
        serve("/alerts/channels/c1", body: "frame=\n" + deploy())

        try await openPanel()

        try await wait("the alert of the server") { self.pages() == ["c1.k1"] }
        let read = try XCTUnwrap(asked("/alerts/channels/c1").first)
        XCTAssertTrue(read.value(forHTTPHeaderField: "Authorization")?.hasPrefix("Nostr ") == true)
        XCTAssertEqual(run?.state.face.node("c1.k1.head.from")?.block.value("value"), "CI")
        XCTAssertEqual(run?.state.face.node("c1.k1.detail")?.block.value("value"), "14 commits")
    }

    func testTheClockReadsTheServerOnlyWhileThePanelIsOpenAndNothingWaitsForATimer() async throws {
        try haveChannels()
        try await openPanel()
        try await wait("the first read") { self.asked("/alerts/channels/c1").count == 1 }
        try await tick()
        XCTAssertEqual(asked("/alerts/channels/c1").count, 2)

        model.panelWillHide()
        let asking = Task { try await self.alerts(["add", "id=push", "title=Push?", "approve=Push"]) }
        try await wait("the local ask waits", asking: { try await self.alerts(["list"]).output.contains("push") })
        try await tick()

        XCTAssertEqual(asked("/alerts/channels/c1").count, 2)
        XCTAssertEqual(readTimers(), [])
        let removed = try await alerts(["remove", "id=push"])
        XCTAssertEqual(removed.code, 0, removed.errors)
        let ended = try await asking.value
        XCTAssertEqual(ended.code, 4)
    }

    func testWhileAnAlertOfTheServerAsksATimerReadsTheServerEachQuarterHourUntilNoneDoes() async throws {
        try haveChannels()
        serve("/alerts/channels/c1", body: "frame=\n" + deploy())
        try await openPanel()
        try await wait("the read timer") { self.readTimers().count == 1 }
        let at = try XCTUnwrap(readTimers().first?.at)
        XCTAssertEqual(at.timeIntervalSinceNow, 900, accuracy: 60)
        model.panelWillHide()

        let first = try await alerts(["read"])
        XCTAssertEqual(first.code, 0, first.errors)
        XCTAssertEqual(asked("/alerts/channels/c1").count, 2)
        XCTAssertEqual(readTimers().count, 1)

        serve("/alerts/channels/c1", body: "frame=\n")
        let second = try await alerts(["read"])
        XCTAssertEqual(second.code, 0, second.errors)
        XCTAssertEqual(asked("/alerts/channels/c1").count, 3)
        XCTAssertEqual(readTimers(), [])
    }

    func testAnAnswerOnTheCardIsPostedWithTheButtonAndTheAlertLeaves() async throws {
        try haveChannels()
        serve("/alerts/channels/c1", body: "frame=\n" + deploy())
        serve("/alerts/channels/c1/k1/answer?version=1")
        try await openPanel()
        try await select()

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return", isCommand: true)))

        try await wait("the answer") { self.asked("/alerts/channels/c1/k1/answer?version=1").first?.httpMethod == "POST" }
        XCTAssertEqual(body(of: try XCTUnwrap(asked("/alerts/channels/c1/k1/answer?version=1").first)), "button=approve\n")
        try await wait("the empty card") { self.pages().isEmpty }
    }

    func testADismissOfAServerAlertIsPostedAsClosed() async throws {
        try haveChannels()
        serve("/alerts/channels/c1", body: "frame=\n\nitem=k2\nversion=1\ntitle=Build passed\ndue=\(due(in: 600))\n")
        serve("/alerts/channels/c1/k2/answer?version=1")
        try await openPanel()
        try await select()

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "backspace")))

        try await wait("the close") { self.asked("/alerts/channels/c1/k2/answer?version=1").count == 1 }
        XCTAssertEqual(body(of: try XCTUnwrap(asked("/alerts/channels/c1/k2/answer?version=1").first)), "status=closed\n")
    }

    func testAnAnswerThatTheChannelAlreadyHasLeavesTheAlertGoneAndIsNotSentAgain() async throws {
        try haveChannels()
        serve("/alerts/channels/c1", body: "frame=\n" + deploy())
        serve("/alerts/channels/c1/k1/answer?version=1", 409, body: "{\"error\":\"The alert has its answer.\",\"reason\":\"answered\"}")
        try await openPanel()
        try await select()
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return", isCommand: true)))
        try await wait("the answer") { self.asked("/alerts/channels/c1/k1/answer?version=1").count == 1 }
        try await wait("the empty card") { self.pages().isEmpty }

        serve("/alerts/channels/c1", body: "frame=\n")
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }
        model.panelWillHide()
        try await openPanel()
        try await wait("the second read") { self.asked("/alerts/channels/c1").count == 2 }
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }

        XCTAssertEqual(asked("/alerts/channels/c1/k1/answer?version=1").count, 1)
        XCTAssertEqual(pages(), [])
    }

    func testAnAnswerThatCouldNotBeSentKeepsTheAlertAwayAndIsSentAtTheNextRead() async throws {
        try haveChannels()
        serve("/alerts/channels/c1", body: "frame=\n" + deploy())
        serve("/alerts/channels/c1/k1/answer?version=1", 503, body: "{\"error\":\"busy\"}")
        try await openPanel()
        try await select()
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return", isCommand: true)))
        try await wait("the first try") { self.asked("/alerts/channels/c1/k1/answer?version=1").count == 1 }
        try await wait("the empty card") { self.pages().isEmpty }

        serve("/alerts/channels/c1/k1/answer?version=1")
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }
        model.panelWillHide()
        try await openPanel()

        try await wait("the second try") { self.asked("/alerts/channels/c1/k1/answer?version=1").count == 2 }
        XCTAssertEqual(body(of: try XCTUnwrap(asked("/alerts/channels/c1/k1/answer?version=1").last)), "button=approve\n")
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }
        XCTAssertEqual(pages(), [])
    }

    func testAnAlertGoneFromTheServerLeavesTheCardAndAnExpiredOneNeverShows() async throws {
        try haveChannels()
        serve("/alerts/channels/c1", body: "frame=\n" + deploy() + deploy("k2", in: -60))
        try await openPanel()
        try await wait("the alert of the server") { self.pages() == ["c1.k1"] }

        serve("/alerts/channels/c1", body: "frame=\n")
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }
        model.panelWillHide()
        try await openPanel()

        try await wait("the empty card") { self.pages().isEmpty }
    }

    private func press() async throws {
        try await openPanel()
        try await select()
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return", isCommand: true)))
    }

    private var toasts: [String] {
        model.toasts.queue.map(\.note.words)
    }

    func testAnAnswerToAnAlertThatItsSenderRemovedSaysThatItWasNotSent() async throws {
        try haveChannels()
        serve("/alerts/channels/c1", body: "frame=\n" + deploy())
        serve("/alerts/channels/c1/k1/answer?version=1", 409, body: "{\"error\":\"The sender removed the alert.\",\"reason\":\"removed\"}")

        try await press()

        try await wait("the words") { self.toasts.contains("CI removed this alert, so your answer wasn't sent.") }
        try await wait("the empty card") { self.pages().isEmpty }
    }

    func testAnAnswerToWordsThatChangedSaysSoAndShowsTheNewOnesWhichTakeTheNextAnswer() async throws {
        try haveChannels()
        serve("/alerts/channels/c1", body: "frame=\n" + deploy())
        serve("/alerts/channels/c1/k1/answer?version=1", 409, body: "{\"error\":\"changed\",\"reason\":\"changed\"}")
        serve("/alerts/channels/c1/k1/answer?version=2")
        try await openPanel()
        try await select()
        serve("/alerts/channels/c1", body: "frame=\n" + deploy(version: 2, title: "Promote build 413?"))

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return", isCommand: true)))

        try await wait("the words") { self.toasts.contains("CI changed this alert, so your answer wasn't sent.") }
        try await wait("the new question") { self.run?.state.face.node("c1.k1.title")?.block.value("value") == "Promote build 413?" }
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }
        try await select()
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return", isCommand: true)))
        try await wait("the answer") { self.asked("/alerts/channels/c1/k1/answer?version=2").count == 1 }
    }

    func testAnAlertThatItsSenderChangesChangesInPlace() async throws {
        try haveChannels()
        serve("/alerts/channels/c1", body: "frame=\n" + deploy())
        try await openPanel()
        try await wait("the alert") { self.pages() == ["c1.k1"] }
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }

        serve("/alerts/channels/c1", body: "frame=\n" + deploy(version: 2, title: "Promote build 413?"))
        try await tick()

        try await wait("the new question") { self.run?.state.face.node("c1.k1.title")?.block.value("value") == "Promote build 413?" }
        XCTAssertEqual(pages(), ["c1.k1"])
    }

    func testAChannelThatCannotBeReadKeepsItsAlertsWhileAnotherIsRead() async throws {
        try haveChannels([("c1", "CI"), ("c2", "Home")])
        serve("/alerts/channels/c1", body: "frame=\n" + deploy())
        serve("/alerts/channels/c2", body: "frame=\n" + deploy("k9"))
        try await openPanel()
        try await wait("both alerts") { Set(self.pages()) == ["c1.k1", "c2.k9"] }
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }

        serve("/alerts/channels/c1", 503, body: "{\"error\":\"busy\"}")
        serve("/alerts/channels/c2", body: "frame=\n")
        try await tick()

        try await wait("the one that stays") { self.pages() == ["c1.k1"] }
    }

    func testTwoChannelsWithTheSameIdShowAnAlertEach() async throws {
        try haveChannels([("c1", "CI"), ("c2", "Home")])
        serve("/alerts/channels/c1", body: "frame=\n" + deploy("deploy"))
        serve("/alerts/channels/c2", body: "frame=\n" + deploy("deploy", title: "Restart the server?"))

        try await openPanel()

        try await wait("both alerts") { Set(self.pages()) == ["c1.deploy", "c2.deploy"] }
    }

    func testAnAnswerIsKeptBeforeTheChannelTakesIt() async throws {
        try haveChannels()
        serve("/alerts/channels/c1", body: "frame=\n" + deploy())

        try await press()

        try await wait("the call that gets no reply") { self.asked("/alerts/channels/c1/k1/answer?version=1").count == 1 }
        XCTAssertTrue(try XCTUnwrap(model.runs.cache.read("outbox", of: "alerts")).value.contains("approve"))
    }
}
