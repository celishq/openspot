import XCTest
@testable import OpenspotCore

final class AlertDeviceTests: PanelCase {
    private let clock = FakeClock()
    private let api = "https://\(UUID().uuidString.lowercased()).example.com"

    override var runClock: RunClock {
        clock.value
    }

    override func places() -> AppPlaces {
        let servers = OpenspotServers(store: OpenspotServers.local.store, registry: OpenspotServers.local.registry, api: api)
        return AppPlaces(environment: environment, home: folder, defaults: defaults, trash: trash, defaultConfig: defaultConfig, disk: configDisk, fetch: Fetch(configuration: FakeWeb.configuration, wait: 30, servers: servers), network: storeNetwork)
    }

    override func setUp() async throws {
        try await super.setUp()
        try model.files.account.keep(try DemoAccount.alice.key())
        serve("/alerts/senders", body: "token=abc.def\n")
        serve("/alerts", body: "")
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

    private var commands: CommandAPI {
        CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
    }

    private func run(_ words: [String]) async throws -> CommandAnswer {
        await (try XCTUnwrap(commands.work(for: CommandRequest(arguments: ["alert"] + words, folder: folder.path))))()
    }

    private func due(in seconds: TimeInterval) -> String {
        (clock.time + seconds).formatted(.iso8601)
    }

    private func deploy(notify: Bool = false, in seconds: TimeInterval = 600) -> String {
        "item=k1\nid=deploy\nfrom=CI\nnotify=\(notify)\ntitle=Promote build 412?\ndetail=14 commits\napprove=Promote\nreject=Cancel\ndue=\(due(in: seconds))\n"
    }

    private func addSender() async throws {
        let added = try await run(["sender", "add", "CI"])
        XCTAssertEqual(added.code, 0, added.errors)
    }

    private func openPanel() {
        model.isShown = true
        model.panelWillShow()
    }

    func testWithNoSenderTheAppAsksNothingAndKeepsNoTimer() async throws {
        await model.reload()
        openPanel()
        relaunch()
        await model.reload()
        openPanel()

        XCTAssertTrue(asked("/alerts").isEmpty)
        XCTAssertEqual(clock.sleepCount, 0)
    }

    func testOnceASenderIsAddedTheAppReadsTheAlertsAndEveryMinuteWithATolerance() async throws {
        serve("/alerts", body: deploy())

        try await addSender()

        try await wait("the remote alert") { self.model.alerts.pending.first?.title == "Promote build 412?" }
        let alert = try XCTUnwrap(model.alerts.pending.first)
        XCTAssertEqual(alert.sender, "CI")
        XCTAssertEqual(alert.buttons.map(\.id), ["reject", "approve"])
        XCTAssertEqual(alert.due, clock.time + 600)
        try await wait("the next read") { self.clock.isSleeping(for: 60) }
        XCTAssertTrue(clock.tolerances.contains { $0 != nil && $0! > .zero })
        let reads = asked("/alerts").count
        clock.advance(by: 60)
        try await wait("a read a minute later") { self.asked("/alerts").count == reads + 1 }
        XCTAssertTrue(asked("/alerts").allSatisfy { $0.value(forHTTPHeaderField: "Authorization")?.hasPrefix("Nostr ") == true })
    }

    func testAMacThatKnowsOfASenderReadsWhenItStartsAndWhenThePanelOpens() async throws {
        try await addSender()
        try await wait("the first read") { !self.asked("/alerts").isEmpty }
        relaunch()
        let before = asked("/alerts").count

        await model.reload()
        try await wait("a read at the start") { self.asked("/alerts").count == before + 1 }
        openPanel()

        try await wait("a read when the panel opens") { self.asked("/alerts").count == before + 2 }
    }

    func testAnAnswerOnTheMacIsPostedWithTheButton() async throws {
        serve("/alerts", body: deploy())
        serve("/alerts/k1/answer")
        try await addSender()
        try await wait("the remote alert") { !self.model.alerts.pending.isEmpty }

        let id = try XCTUnwrap(model.alerts.pending.first?.id)
        try model.alerts.answer(id, pressing: "approve", values: [:])

        try await wait("the answer") { !self.asked("/alerts/k1/answer").isEmpty }
        let request = try XCTUnwrap(asked("/alerts/k1/answer").first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(body(of: request), "button=approve\n")
        XCTAssertTrue(model.alerts.pending.isEmpty)
    }

    func testACloseOnTheMacIsPostedAsClosed() async throws {
        serve("/alerts", body: deploy())
        serve("/alerts/k1/answer")
        try await addSender()
        try await wait("the remote alert") { !self.model.alerts.pending.isEmpty }

        try model.alerts.close(try XCTUnwrap(model.alerts.pending.first?.id))

        try await wait("the close") { !self.asked("/alerts/k1/answer").isEmpty }
        XCTAssertEqual(body(of: try XCTUnwrap(asked("/alerts/k1/answer").first)), "status=closed\n")
    }

    func testAnAnswerThatAnotherMacGaveFirstLeavesTheAlertGone() async throws {
        serve("/alerts", body: deploy())
        serve("/alerts/k1/answer", 409, body: #"{ "error": "The alert has an answer." }"#)
        try await addSender()
        try await wait("the remote alert") { !self.model.alerts.pending.isEmpty }

        try model.alerts.answer(try XCTUnwrap(model.alerts.pending.first?.id), pressing: "approve", values: [:])
        try await wait("the answer") { !self.asked("/alerts/k1/answer").isEmpty }
        serve("/alerts", body: "")
        openPanel()
        let reads = asked("/alerts").count
        try await wait("the next read") { self.asked("/alerts").count > reads }

        XCTAssertTrue(model.alerts.pending.isEmpty)
        XCTAssertTrue(model.toasts.queue.isEmpty)
    }

    func testAnAnswerThatCouldNotBeSentKeepsTheAlertAwayAndIsSentAgain() async throws {
        serve("/alerts", body: deploy())
        serve("/alerts/k1/answer", 0)
        try await addSender()
        try await wait("the remote alert") { !self.model.alerts.pending.isEmpty }

        try model.alerts.answer(try XCTUnwrap(model.alerts.pending.first?.id), pressing: "approve", values: [:])
        try await wait("the first try") { self.asked("/alerts/k1/answer").count == 1 }
        serve("/alerts/k1/answer")
        openPanel()

        try await wait("the second try") { self.asked("/alerts/k1/answer").count == 2 }
        XCTAssertTrue(model.alerts.pending.isEmpty)
        XCTAssertEqual(body(of: try XCTUnwrap(asked("/alerts/k1/answer").last)), "button=approve\n")
    }

    func testAnAlertGoneFromTheServerLeavesTheMac() async throws {
        serve("/alerts", body: deploy())
        try await addSender()
        try await wait("the remote alert") { !self.model.alerts.pending.isEmpty }

        serve("/alerts", body: "")
        openPanel()

        try await wait("the alert leaves") { self.model.alerts.pending.isEmpty }
    }

    func testAnExpiredAlertNeverShows() async throws {
        serve("/alerts", body: deploy(in: -5))

        try await addSender()

        try await wait("the read") { self.clock.isSleeping(for: 60) }
        XCTAssertTrue(model.alerts.pending.isEmpty)
    }

    func testTheListSaysWhichAlertNotifies() async throws {
        serve("/alerts", body: deploy(notify: true))
        try await addSender()
        try await wait("the remote alert") { !self.model.alerts.pending.isEmpty }

        let listed = try await run(["list"])

        XCTAssertEqual(TextBlock.blocks(in: listed.output).first?.value("notify"), "true")
    }

    func testRemovingTheLastSenderStopsTheReads() async throws {
        serve("/alerts/senders/CI")
        try await addSender()
        try await wait("the next read") { self.clock.isSleeping(for: 60) }

        serve("/alerts/senders", body: "")
        let removed = try await run(["sender", "remove", "CI"])
        XCTAssertEqual(removed.code, 0, removed.errors)
        try await wait("no timer") { self.clock.sleepCount == 0 }
        let reads = asked("/alerts").count
        openPanel()
        relaunch()
        await model.reload()

        XCTAssertEqual(asked("/alerts").count, reads)
    }

    func testWithNoAccountTheReadsStop() async throws {
        try await addSender()
        try await wait("the next read") { self.clock.isSleeping(for: 60) }
        let reads = asked("/alerts").count

        try model.files.account.remove()
        clock.advance(by: 60)

        try await wait("no timer") { self.clock.sleepCount == 0 }
        XCTAssertEqual(asked("/alerts").count, reads)
    }
}
