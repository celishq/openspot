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
        XCTAssertEqual(ask.value("left"), "600")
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

    private let fyi = ["--title", "Build passed"]

    func testAnAlertWithNoButtonsAnswersItsProgramAtOnceAndLeavesWhenItsTimeRunsOut() async throws {
        let answer = try await work(fyi + ["--timeout", "10m"])()
        XCTAssertEqual(answer, CommandAnswer(output: ""))
        XCTAssertEqual(model.alerts.pending.first?.title, "Build passed")
        try await wait("the limit") { self.clock.isSleeping(for: 600) }

        clock.advance(by: 600)

        try await wait("the empty queue") { self.model.alerts.pending.isEmpty }
    }

    func testAnAlertLeavesWithFiveWhenItsTimeRunsOut() async throws {
        let task = try await send(push + ["--timeout", "10m"])
        try await wait("the limit") { self.clock.isSleeping(for: 600) }

        clock.advance(by: 600)

        let answer = await task.value
        XCTAssertEqual(answer, CommandAnswer(errors: "The time ran out before an answer came.\n", code: 5))
        XCTAssertTrue(model.alerts.pending.isEmpty)
    }

    func testAnAlertLeavesWhenItsCommandStops() async throws {
        let task = try await send(push)

        task.cancel()

        let answer = await task.value
        XCTAssertEqual(answer.code, 1)
        try await wait("the empty queue") { self.model.alerts.pending.isEmpty }
    }

    func testNoTitleOrAWrongTimeShowsNothing() async throws {
        let bare = try await work([])()
        let time = try await work(push + ["--timeout", "soon"])()

        XCTAssertEqual(bare.code, 2)
        XCTAssertEqual(time.code, 2)
        XCTAssertTrue(model.alerts.pending.isEmpty)
    }

    private func view(_ value: Int) -> [String] {
        ["--title", "Push?", "--view", "number=n\ntitle=Errors\nvalue=\(value)\n\nbutton=approve\ntitle=Push\n"]
    }

    func testALaterCallWithTheSameIdChangesTheAlertAndTheFirstCallGetsTheAnswer() async throws {
        let first = try await send(push + ["--id", "deploy"])
        let id = try await id()

        let later = try await work(view(4) + ["--id", "deploy"])()

        XCTAssertEqual(later, CommandAnswer(output: ""))
        let blocks = try await listed()
        XCTAssertEqual(blocks.map { $0.fields.first?.value }, [id])
        XCTAssertNotNil(blocks.first?.value("view"))
        _ = try await work(["answer", id, "approve"])()
        let answer = await first.value
        XCTAssertEqual(answer.output, "button=approve\n")
    }

    func testACallThatGivesAWaitlessAlertButtonsWaitsForTheAnswer() async throws {
        _ = try await work(fyi + ["--id", "build"])()

        let task = Task { [work = try work(push + ["--id", "build"])] in await work() }
        try await wait("the question") { self.model.alerts.pending.first?.waits == true }
        XCTAssertEqual(model.alerts.pending.count, 1)
        _ = try await work(["answer", try XCTUnwrap(model.alerts.pending.first?.id.uuidString), "approve"])()

        let answer = await task.value
        XCTAssertEqual(answer.output, "button=approve\n")
    }

    func testAChangedTimeTakesThePlaceOfTheOldLimit() async throws {
        let first = try await send(push + ["--id", "deploy", "--timeout", "10m"])
        try await wait("the limit") { self.clock.isSleeping(for: 600) }
        _ = try await work(push + ["--id", "deploy", "--timeout", "20m"])()
        try await wait("the new limit") { self.clock.isSleeping(for: 1_200) }

        clock.advance(by: 600)
        XCTAssertFalse(model.alerts.pending.isEmpty)
        clock.advance(by: 600)

        let answer = await first.value
        XCTAssertEqual(answer.code, 5)
    }

    func testRemoveTakesAnAlertAwayAndItsCallFails() async throws {
        let task = try await send(push + ["--id", "deploy"])

        _ = try await work(["--remove", "other"])()
        XCTAssertFalse(model.alerts.pending.isEmpty)
        let removed = try await work(["--remove", "deploy"])()

        let answer = await task.value
        XCTAssertEqual(removed, CommandAnswer(output: ""))
        XCTAssertEqual(answer.code, 1)
        XCTAssertTrue(model.alerts.pending.isEmpty)
    }

    func testTheTitleIsAFlagOrOneWordAnywhereButNotBoth() async throws {
        let task = try await send(["Push?", "--approve", "Push"])
        XCTAssertEqual(model.alerts.pending.first?.title, "Push?")
        XCTAssertEqual(model.alerts.pending.first?.waits, true)
        task.cancel()
        _ = await task.value

        for words in [["Push", "this"], ["Push?", "--title", "Pull?"], ["Push?", "--button", "Push"]] {
            XCTAssertTrue(api.call(of: CommandRequest(arguments: ["alert"] + words, folder: folder.path))?.call is CallFault, "\(words)")
        }
    }

    func testAnAlertOfASpotHidesTheSecretsOfItsSettingsInAllThatItShows() async throws {
        try script("deploy", toml: "title = 'Deploy'\n\n[settings]\ntoken = 'secret'", "true")
        let secrets = SecretStore(file: folder.appendingPathComponent("secrets.json"))
        try secrets.keep("k3y-value", key: "token", of: "deploy")
        model.runs.secrets = secrets
        await model.reload()
        let shown = [
            ["Use k3y-value?", "--detail", "With k3y-value", "--approve", "Send k3y-value", "--reject", "Drop k3y-value", "--form", "field=note\ntitle=k3y-value\n"],
            ["Used", "--view", "text=words\nvalue=k3y-value\n"]
        ]

        for words in shown {
            let work = try XCTUnwrap(api.work(for: CommandRequest(arguments: ["alert"] + words, folder: folder.path, caller: model.runs.callers.issue(for: try XCTUnwrap(model.runs.byID["deploy"]).spot))))
            let task = Task { await work() }
            try await wait("the alert") { !self.model.alerts.pending.isEmpty }
            let alert = try XCTUnwrap(model.alerts.pending.first)
            let printed = try await self.work(["list"])().output
            XCTAssertFalse("\(alert)".contains("k3y-value"), words[0])
            XCTAssertFalse(printed.contains("k3y-value"), words[0])
            XCTAssertTrue(printed.contains("•••"), words[0])
            model.alerts.end(alert.id, .closed)
            _ = await task.value
            try await wait("the empty queue") { self.model.alerts.pending.isEmpty }
        }
    }
}
