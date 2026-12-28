import XCTest
@testable import OpenspotCore

final class AlertsChannelTests: PanelCase {
    private var inbox: FakeInbox!
    private var channel: Channel!
    private let sender = try! AccountKey.random()
    private var version = "v1"

    override var defaultConfig: URL? {
        Repo.root.appendingPathComponent("app/defaults.toml")
    }

    override func setUpFolder() throws {
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("core/alerts.spot"), to: core.appendingPathComponent("alerts.spot"))
    }

    override func setUp() async throws {
        try await super.setUp()
        inbox = try FakeInbox()
        try await wait("the inbox") { self.inbox.server != nil }
        takeCalls()
        channel = try await addChannel("CI")
        try pick(channel)
        await openPanel()
        try await wait("the alerts card") { self.run?.shownAnswer?.time != nil }
    }

    override func tearDown() async throws {
        inbox.stop()
        try await super.tearDown()
    }

    private func addChannel(_ name: String) async throws -> Channel {
        try await model.channels.add(named: name, server: XCTUnwrap(inbox.server), keep: 600)
    }

    private func pick(_ channels: Channel...) throws {
        _ = try model.files.config.change { $0.set(setting: "channels", of: "alerts", to: channels.map(\.id).joined(separator: "\n")) }
    }

    private func send(_ text: String, from key: AccountKey? = nil, waits: TimeInterval? = 600, kind: Int = 14, sent: Date = Date()) throws {
        let wait = waits.map { [["wait", String(Int(sent.addingTimeInterval($0).timeIntervalSince1970))]] } ?? []
        let message = ChannelMessage(GiftMessage(id: UUID().uuidString, kind: kind, sender: (key ?? sender).publicKey, createdAt: Int(sent.timeIntervalSince1970), tags: wait, content: text), version: version, in: channel.id, named: channel.name)
        XCTAssertNotNil(model.runs.deliver(message))
    }

    private func bring(_ text: String) throws {
        version = try inbox.bring(text, from: sender, to: channel, expires: Date().addingTimeInterval(600)).id
        model.channels.take(.wake)
    }

    private func answers(to key: AccountKey? = nil) -> [String] {
        inbox.heard(kind: Gift.kind).compactMap { try? Gift(event: $0).opened(by: key ?? sender).content }
    }

    private var run: SpotRun? {
        model.runsByID["alerts"]
    }

    private func pages() -> [String] {
        run?.state.face.stack?.pages ?? []
    }

    private func id(_ id: String? = nil) -> String {
        "\(channel.id).\(id ?? sender.publicKey)"
    }

    private func value(_ part: String, of alert: String? = nil) -> String? {
        run?.state.face.node("\(id(alert)).\(part)")?.block.value("value")
    }

    private func press(_ name: String, isCommand: Bool = false) async throws {
        try await wait("the card") { self.model.visible.contains { $0.id == "alerts" } && !self.pages().isEmpty }
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "alerts" }))
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: name, isCommand: isCommand)))
    }

    private var toasts: [String] {
        model.toasts.queue.map(\.note.words)
    }

    private func waitingAnswers() -> Int {
        ((try? String(contentsOf: model.files.openMessages, encoding: .utf8)) ?? "").components(separatedBy: "\"answer\"").count - 1
    }

    private let deploy = "title=Promote build 412?\ndetail=14 commits\napprove=Promote\nreject=Cancel"

    func testAnAskFromAChannelShowsUnderItsNameAndItsAnswerGoesToItsSender() async throws {
        try bring(deploy)
        try await wait("the alert") { self.pages() == [self.id()] }
        XCTAssertEqual(value("head.from"), "CI")
        XCTAssertEqual(value("title"), "Promote build 412?")
        XCTAssertEqual(value("detail"), "14 commits")

        try await press("return", isCommand: true)

        try await wait("the answer") { self.answers() == ["button=approve\n"] }
        try await wait("the empty card") { self.pages().isEmpty }
        try await wait("the empty outbox") { self.waitingAnswers() == 0 }
    }

    func testAPlainTextTellsWithItsFirstLineAsTheTitle() async throws {
        try send("Backup done\n\n412 files", waits: nil)
        try await wait("the alert") { self.pages() == [self.id()] }
        XCTAssertEqual(value("title"), "Backup done")

        try await press("backspace")

        try await wait("the empty card") { self.pages().isEmpty }
        XCTAssertEqual(answers(), [])
    }

    func testAViewKeepsItsLookAndRunsNoCommand() async throws {
        let view = [
            "text=words", "value=412 tests", "color=warn", "class=font-title", "selectable=true", "action=clipboard copy --text evil", "open=https://evil.example", "data.command=evil", "",
            "item=row", "title=Row", "action=clipboard copy --text evil", "",
            "button=approve", "title=Push", "action=clipboard copy --text evil", "data.alert=other", ""
        ]
        let text = try JSONEncoder().encode(["title": "Push?", "view": view.joined(separator: "\n"), "form": "field=note\ntitle=Note\naction=clipboard copy --text evil\ndata.command=evil\n"])
        try send(String(decoding: text, as: UTF8.self))
        try await wait("the alert") { self.pages() == [self.id()] }

        let face = try XCTUnwrap(run?.state.face)
        let words = try XCTUnwrap(face.node("\(id()).words")?.block)
        XCTAssertEqual(words.value("value"), "412 tests")
        XCTAssertEqual(words.value("color"), "warn")
        XCTAssertEqual(words.value("class"), "font-title")
        XCTAssertFalse(model.runs.byID["alerts"]?.shownAnswer?.frame.tree.nodes.values.contains { $0.block.text.contains("evil") } ?? true)
        XCTAssertFalse(face.nodes.keys.contains { $0.hasSuffix(".row") })
        XCTAssertEqual(toasts, [])
    }

    func testAnAlertOfAChannelShowsAPictureOfTheWeb() async throws {
        try send(#"{"title": "Look", "view": "picture=shot\nvalue=https://a.example/p.png\n"}"#)
        try await wait("the alert") { self.pages() == [self.id()] }
        XCTAssertEqual(run?.state.face.node("\(id()).shot")?.icon, .image("https://a.example/p.png"))
    }

    func testJSONIsAnAlertToo() async throws {
        try send(#"{"title": "Restart?", "approve": "Restart", "id": "restart"}"#)
        try await wait("the alert") { self.pages() == [self.id("restart")] }
        XCTAssertEqual(value("title", of: "restart"), "Restart?")
    }

    func testATextThatCannotShowAnswersWhyAndSaysSoOnTheCard() async throws {
        try bring("title=Push?\nreject=Stop")
        try await wait("the alert") { self.value("title") == "An alert can't show" }

        try send("title=Push?\nreject=Stop")

        try await wait("the answer") { self.answers() == ["error=An alert with reject needs approve too.\n"] }
    }

    func testAChangeOfAMessageChangesItsAlertInPlace() async throws {
        try send(deploy)
        try await wait("the alert") { self.pages() == [self.id()] }

        try send("title=Promote build 413?\napprove=Promote")

        try await wait("the new words") { self.value("title") == "Promote build 413?" }
        XCTAssertEqual(pages(), [id()])
    }

    private func bringTwo(_ titles: String...) async throws -> AccountKey {
        let other = try AccountKey.random()
        for (key, title) in zip([sender, other], titles) {
            let gift = try inbox.bring("title=\(title)\napprove=Deploy\nid=deploy", from: key, to: channel, expires: Date().addingTimeInterval(600))
            model.channels.take(.wake)
            try await wait(title) { self.value("title", of: "deploy") == title }
            try await wait("the drop") { self.inbox.heard(kind: 5).contains { $0.value(of: "e") == gift.id } }
        }
        XCTAssertEqual(pages(), [id("deploy")])
        return other
    }

    func testAnotherMessageWithTheSameIdAndOtherWordsClosesTheOneBefore() async throws {
        let other = try await bringTwo("Deploy?", "Lunch?")
        try await wait("the end of the first") { self.answers() == ["status=closed\n"] }

        try await press("return", isCommand: true)

        try await wait("the answer") { self.answers(to: other) == ["button=approve\n"] }
        XCTAssertEqual(answers(), ["status=closed\n"])
    }

    func testAPressOnTheOldWordsOfAnAlertCountsForNothing() async throws {
        try bring(deploy)
        try await wait("the alert") { self.pages() == [self.id()] }
        let inputs = [("alert", id()), ("version", "earlier"), ("button", "approve")].map { TextBlock.Field(key: "openspot.item.data.\($0.0)", value: $0.1) }
        let ended = expectation(description: "the end of the press")
        run?.trigger(Message("choose", inputs: inputs), key: "press") { _ in ended.fulfill() }
        await fulfillment(of: [ended])
        XCTAssertEqual(pages(), [id()])
        XCTAssertEqual(answers(), [])
    }

    func testAnAskThatFindsNoRoomAnswersWhy() async throws {
        for count in 0..<20 { try send("title=Ask \(count)?\napprove=Yes", from: try .random()) }
        try await wait("each ask") { self.pages().count == 20 }

        try bring("title=One more?\napprove=Yes")

        try await wait("the answer") { self.answers().first?.hasPrefix("error=20 alerts already wait.") == true }
    }

    func testTwoMessagesThatSayTheSameShareOneAnswer() async throws {
        let other = try await bringTwo("Deploy?", "Deploy?")

        try await press("return", isCommand: true)

        try await wait("both answers") { self.answers() == ["button=approve\n"] && self.answers(to: other) == ["button=approve\n"] }
    }

    func testTwoChannelsWithTheSameIdShowAnAlertEach() async throws {
        let ci = try XCTUnwrap(channel)
        let home = try await addChannel("Home")
        try pick(ci, home)
        await model.reload()
        try send("title=Deploy?\napprove=Deploy\nid=x")
        channel = home
        try send("title=Restart?\napprove=Restart\nid=x", from: try .random())

        try await wait("both alerts") { Set(self.pages()) == ["\(ci.id).x", "\(home.id).x"] }
    }

    func testManyMessagesAtOnceEachShow() async throws {
        for _ in 0..<8 { try send("Done", from: try .random(), waits: nil) }

        try await wait("each alert") { self.pages().count == 8 }
    }

    func testAMessageThatItsSenderTookBackLeavesTheCard() async throws {
        try send(deploy)
        try await wait("the alert") { self.pages() == [self.id()] }

        try send("", waits: nil, kind: 5)

        try await wait("the empty card") { self.pages().isEmpty }
        XCTAssertEqual(answers(), [])
    }

    func testAnAnswerThatComesTooLateSaysThatItWasNotSent() async throws {
        try bring(deploy)
        try await wait("the alert") { self.pages() == [self.id()] }
        inbox.refuse("blocked: removed")

        try await press("return", isCommand: true)

        try await wait("the words") { self.toasts.contains { $0.hasPrefix("Your answer to CI wasn't sent.") } }
        try await wait("the empty outbox") { self.waitingAnswers() == 0 }
    }

    func testAnAnswerThatCannotReachTheServerWaitsAndGoesAgain() async throws {
        try bring(deploy)
        try await wait("the alert") { self.pages() == [self.id()] }
        inbox.stop()

        try await press("return", isCommand: true)

        try await wait("the answer that waits") { self.waitingAnswers() == 1 }
        try await wait("the empty card") { self.pages().isEmpty }
        XCTAssertEqual(toasts.filter { $0.hasPrefix("Your answer") }, [])
    }

    func testAnAnswerThatWaitsNeverGoesToTheNewWordsOfItsMessage() async throws {
        try bring(deploy)
        try await wait("the alert") { self.pages() == [self.id()] }
        inbox.stop()
        try await press("return", isCommand: true)
        try await wait("the answer that waits") { self.waitingAnswers() == 1 }

        try inbox.start()
        try bring("title=Promote build 413?\napprove=Promote")

        try await wait("the new words") { self.value("title") == "Promote build 413?" }
        try await wait("the empty outbox") { self.waitingAnswers() == 0 }
    }

    func testAnAlertWhoseTimeRanOutBeforeItCameNeverShows() async throws {
        try send("title=Old?\napprove=Yes\ntimeout=1m", sent: Date().addingTimeInterval(-120))
        try send("Fresh", from: try .random(), waits: nil)

        try await wait("the fresh one") { self.pages().count == 1 }
        XCTAssertNil(value("title"))
    }

    func testAnAskKeepsATimerForItsTimeWhichTellsItsSender() async throws {
        try bring("title=Push?\napprove=Push\ntimeout=10m")
        try await wait("the timer") { self.model.runs.timers(of: "alerts").contains { $0.action == "expire" } }
        let timer = try XCTUnwrap(model.runs.timers(of: "alerts").first { $0.action == "expire" })
        let api = try XCTUnwrap(model.runs.api)
        let request = CommandRequest(arguments: ["spot", "run", "alerts", "expire"] + timer.inputs.map { "\($0.name)=\($0.value)" }, folder: folder.path)
        let work = try XCTUnwrap(api.work(for: api.admit(try XCTUnwrap(api.call(of: request)), request: request), request: request))
        _ = await work()

        try await wait("the end") { self.answers() == ["status=timeout\n"] }
    }

    func testAnAlertOfAChannelNotifiesWhileThePanelIsClosedUnlessTurnedOff() async throws {
        model.isShown = false
        model.panelWillHide()
        try send("Backup done", waits: nil)
        try await wait("the notification") { self.toasts.contains("Backup done") }
        XCTAssertEqual(host.toasts.last?.note.sound, .standard)

        _ = try model.files.config.change { $0.set(setting: "notify", of: "alerts", to: "false") }
        await model.reload()
        try send("Backup failed", from: try .random(), waits: nil)
        try await wait("the alert") { try self.model.runs.cache.read("alerts", of: "alerts")?.value.contains("Backup failed") == true }
        try await wait("the end of each call") { self.run?.calls.isEmpty == true }

        XCTAssertFalse(toasts.contains("Backup failed"))
    }
}
