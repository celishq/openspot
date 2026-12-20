import XCTest
@testable import OpenspotCore

final class AlertCommandTests: PanelCase {
    private let clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    private let push = ["--title", "Push?", "--reject", "Stop", "--approve", "Push"]

    private var api: CommandAPI {
        CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
    }

    private func work(_ words: [String]) throws -> CommandAPI.Work {
        try XCTUnwrap(api.work(for: CommandRequest(arguments: ["alert"] + words, folder: folder.path)))
    }

    private func send(_ words: [String]) async throws -> Task<CommandAnswer, Never> {
        let work = try work(words)
        let before = model.alerts.pending.count
        let task = Task { await work() }
        try await wait("the alert") { self.model.alerts.pending.count == before + 1 }
        return task
    }

    private func listed() async throws -> [TextBlock] {
        let answer = try await work(["list"])()
        XCTAssertEqual(answer.code, 0, answer.errors)
        return TextBlock.blocks(in: answer.output)
    }

    private func id() async throws -> String {
        let blocks = try await listed()
        return try XCTUnwrap(blocks.first?.fields.first?.value)
    }

    func testListPrintsEachPendingAlertWithAllItsCardNeeds() async throws {
        let task = try await send(push + ["--from", "CI", "--detail", "14 commits", "--icon", "hammer", "--timeout", "10m"])
        _ = try await work(["Build passed", "--view", "text=words\nvalue=412 tests\n"])()

        let blocks = try await listed()

        XCTAssertEqual(blocks.count, 2)
        let ask = blocks[0]
        XCTAssertEqual(ask.value("title"), "Push?")
        XCTAssertEqual(ask.value("detail"), "14 commits")
        XCTAssertEqual(ask.value("icon"), "hammer")
        XCTAssertEqual(ask.value("from"), "CI")
        XCTAssertEqual(ask.value("waits"), "true")
        XCTAssertEqual(ask.value("due"), (clock.time + 600).formatted(.iso8601))
        XCTAssertEqual(ask.fields.filter { $0.key.hasPrefix("button.") }.map(\.key), ["button.reject", "button.approve"])
        XCTAssertEqual(ask.value("button.approve"), "Push")
        XCTAssertEqual(ask.value("shortcut.approve"), "return")
        XCTAssertEqual(ask.value("shortcut.reject"), "backspace")
        XCTAssertEqual(blocks[1].value("waits"), "false")
        XCTAssertEqual(blocks[1].value("view"), "text=words\nvalue=412 tests\n")
        task.cancel()
        _ = await task.value
    }

    func testAnswerEndsTheWaitWithTheButtonAndTheFields() async throws {
        let task = try await send(["--title", "Note?", "--form", "field=note\ntitle=Note\n", "--approve", "Push"])
        let id = try await id()

        let answered = try await work(["answer", id, "approve", "note=Ship it"])()

        XCTAssertEqual(answered, CommandAnswer(output: ""))
        let answer = await task.value
        XCTAssertEqual(answer.output, "button=approve\nnote=Ship it\n")
        XCTAssertTrue(model.alerts.pending.isEmpty)
    }

    func testAnAnswerNeedsAButtonOfTheAlertAndEachRequiredField() async throws {
        let task = try await send(["--title", "Name?", "--form", "field=name\ntitle=Name\nrequired=true\n", "--approve", "Push"])
        let id = try await id()

        let wrong = try await work(["answer", id, "nope"])()
        let empty = try await work(["answer", id, "approve"])()
        let unknown = try await work(["answer", UUID().uuidString, "approve"])()
        let bad = try await work(["answer", "deploy", "approve"])()

        XCTAssertEqual(wrong.code, 1)
        XCTAssertEqual(empty.errors, "Fill in Name first.\n")
        XCTAssertEqual(unknown.code, 1)
        XCTAssertEqual(bad.code, 1)
        XCTAssertEqual(model.alerts.pending.count, 1)
        task.cancel()
        _ = await task.value
    }

    func testCloseEndsTheWaitWithFourAndDismissesAnAlertThatTells() async throws {
        let task = try await send(push)
        _ = try await work(["Build passed"])()
        let ids = try await listed().compactMap { $0.fields.first?.value }

        for id in ids { _ = try await work(["close", id])() }

        let answer = await task.value
        XCTAssertEqual(answer.code, 4)
        XCTAssertTrue(model.alerts.pending.isEmpty)
    }

    func testTheFirstAnswerWins() async throws {
        let task = try await send(push)
        let id = try await id()

        _ = try await work(["answer", id, "reject"])()
        let later = try await work(["answer", id, "approve"])()

        XCTAssertEqual(later.code, 1)
        let answer = await task.value
        XCTAssertEqual(answer.output, "button=reject\n")
    }

    func testEachChangeOfTheListReachesASpotThatListensAsAnEvent() async throws {
        try script("listens", toml: "[on]\n\"openspot.alert.change\" = true", "echo \"$1\" >> '\(path("heard"))'\nprintf 'frame=\\n'")
        await model.reload()

        let task = try await send(push)
        try await wait("the arrival") { self.log("heard").count == 1 }
        let id = try await id()
        _ = try await work(["answer", id, "approve"])()
        _ = await task.value

        try await wait("the leave") { self.log("heard").count == 2 }
        XCTAssertEqual(Set(log("heard")), ["openspot.alert.change"])
    }
}
