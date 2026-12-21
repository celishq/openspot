import XCTest
@testable import OpenspotCore

final class AlertsServerTests: PanelCase {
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
        serve("/alerts", body: "")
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

    private func deploy(_ key: String = "k1", in seconds: TimeInterval = 600) -> String {
        "item=\(key)\nid=deploy\nfrom=CI\nnotify=false\ntitle=Promote build 412?\ndetail=14 commits\napprove=Promote\nreject=Cancel\ndue=\(due(in: seconds))\n"
    }

    private func haveSender() async throws {
        serve("/alerts/senders", body: "item=CI\nmade=2026-12-20T10:00:00Z\nnotify=false\n")
        model.openSettings(at: .page(.spotOf("alerts")))
        try await wait("the senders") { self.model.settingsBook.settingItems["alerts/senders"]?.items.map(\.title) == ["CI"] }
        model.closeHub()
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
        try await wait("the run of the clock") { self.run?.answered == time }
    }

    private func pages() -> [String] {
        run?.state.face.stack?.pages ?? []
    }

    private func openPanel() async throws {
        clock.advance(by: 6)
        model.isShown = true
        model.panelWillShow()
        try await wait("the alerts card") { self.run?.answered != nil }
    }

    private func select() async throws {
        try await wait("a page") { !self.pages().isEmpty && self.model.visible.contains { $0.id == "alerts" } && self.model.placements.contains { self.model.visible.indices.contains($0.index) && self.model.visible[$0.index].id == "alerts" } }
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "alerts" }))
    }

    func testWithNoSenderTheSpotAsksTheServerNothing() async throws {
        serve("/alerts", body: deploy())

        try await openPanel()
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }

        XCTAssertTrue(asked("/alerts").isEmpty)
        XCTAssertEqual(pages(), [])
    }

    func testOnceASenderExistsAnOpenOfThePanelReadsTheAlertsSignedAndShowsThem() async throws {
        try await haveSender()
        serve("/alerts", body: deploy())

        try await openPanel()

        try await wait("the alert of the server") { self.pages() == ["remote.k1"] }
        let read = try XCTUnwrap(asked("/alerts").first)
        XCTAssertTrue(read.value(forHTTPHeaderField: "Authorization")?.hasPrefix("Nostr ") == true)
        XCTAssertEqual(run?.state.face.node("remote.k1.head.from")?.block.value("value"), "CI")
        XCTAssertEqual(run?.state.face.node("remote.k1.detail")?.block.value("value"), "14 commits")
    }

    func testTheClockReadsTheServerOnlyWhileThePanelIsOpenAndNothingWaitsForATimer() async throws {
        try await haveSender()
        try await openPanel()
        try await wait("the first read") { self.asked("/alerts").count == 1 }
        try await tick()
        XCTAssertEqual(asked("/alerts").count, 2)

        model.panelWillHide()
        let asking = Task { try await self.alerts(["add", "id=push", "title=Push?", "approve=Push"]) }
        try await wait("the local ask waits", asking: { try await self.alerts(["list"]).output.contains("push") })
        try await tick()

        XCTAssertEqual(asked("/alerts").count, 2)
        XCTAssertEqual(readTimers(), [])
        let removed = try await alerts(["remove", "id=push"])
        XCTAssertEqual(removed.code, 0, removed.errors)
        let ended = try await asking.value
        XCTAssertEqual(ended.code, 4)
    }

    func testWhileAnAlertOfTheServerAsksATimerReadsTheServerEachQuarterHourUntilNoneDoes() async throws {
        try await haveSender()
        serve("/alerts", body: deploy())
        try await openPanel()
        try await wait("the read timer") { self.readTimers().count == 1 }
        let at = try XCTUnwrap(readTimers().first?.at)
        XCTAssertEqual(at.timeIntervalSinceNow, 900, accuracy: 60)
        model.panelWillHide()

        let first = try await alerts(["read"])
        XCTAssertEqual(first.code, 0, first.errors)
        XCTAssertEqual(asked("/alerts").count, 2)
        XCTAssertEqual(readTimers().count, 1)

        serve("/alerts", body: "")
        let second = try await alerts(["read"])
        XCTAssertEqual(second.code, 0, second.errors)
        XCTAssertEqual(asked("/alerts").count, 3)
        XCTAssertEqual(readTimers(), [])
    }

    func testAnAnswerOnTheCardIsPostedWithTheButtonAndTheAlertLeaves() async throws {
        try await haveSender()
        serve("/alerts", body: deploy())
        serve("/alerts/k1/answer")
        try await openPanel()
        try await select()

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return", isCommand: true)))

        try await wait("the answer") { self.asked("/alerts/k1/answer").first?.httpMethod == "POST" }
        XCTAssertEqual(body(of: try XCTUnwrap(asked("/alerts/k1/answer").first)), "button=approve\n")
        try await wait("the empty card") { self.pages().isEmpty }
    }

    func testADismissOfAServerAlertIsPostedAsClosed() async throws {
        try await haveSender()
        serve("/alerts", body: "item=k2\nfrom=CI\nnotify=false\ntitle=Build passed\ndue=\(due(in: 600))\n")
        serve("/alerts/k2/answer")
        try await openPanel()
        try await select()

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "backspace")))

        try await wait("the close") { self.asked("/alerts/k2/answer").count == 1 }
        XCTAssertEqual(body(of: try XCTUnwrap(asked("/alerts/k2/answer").first)), "status=closed\n")
    }

    func testAnAnswerThatAnotherMacGaveFirstLeavesTheAlertGoneAndIsNotSentAgain() async throws {
        try await haveSender()
        serve("/alerts", body: deploy())
        serve("/alerts/k1/answer", 409, body: "{\"error\":\"answered\"}")
        try await openPanel()
        try await select()
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return", isCommand: true)))
        try await wait("the answer") { self.asked("/alerts/k1/answer").count == 1 }
        try await wait("the empty card") { self.pages().isEmpty }

        serve("/alerts", body: "")
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }
        model.panelWillHide()
        try await openPanel()
        try await wait("the second read") { self.asked("/alerts").count == 2 }
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }

        XCTAssertEqual(asked("/alerts/k1/answer").count, 1)
        XCTAssertEqual(pages(), [])
    }

    func testAnAnswerThatCouldNotBeSentKeepsTheAlertAwayAndIsSentAtTheNextRead() async throws {
        try await haveSender()
        serve("/alerts", body: deploy())
        serve("/alerts/k1/answer", 503, body: "{\"error\":\"busy\"}")
        try await openPanel()
        try await select()
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return", isCommand: true)))
        try await wait("the first try") { self.asked("/alerts/k1/answer").count == 1 }
        try await wait("the empty card") { self.pages().isEmpty }

        serve("/alerts/k1/answer")
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }
        model.panelWillHide()
        try await openPanel()

        try await wait("the second try") { self.asked("/alerts/k1/answer").count == 2 }
        XCTAssertEqual(body(of: try XCTUnwrap(asked("/alerts/k1/answer").last)), "button=approve\n")
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }
        XCTAssertEqual(pages(), [])
    }

    func testAnAlertGoneFromTheServerLeavesTheCardAndAnExpiredOneNeverShows() async throws {
        try await haveSender()
        serve("/alerts", body: deploy() + "\n" + deploy("k2", in: -60))
        try await openPanel()
        try await wait("the alert of the server") { self.pages() == ["remote.k1"] }

        serve("/alerts", body: "")
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }
        model.panelWillHide()
        try await openPanel()

        try await wait("the empty card") { self.pages().isEmpty }
    }
}
