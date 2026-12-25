import XCTest
@testable import OpenspotCore

final class ActionTimeoutTests: PanelCase {
    private let clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    override func runs(files: AppPlaces) -> SpotRuns {
        SpotRuns(environment: runEnvironment, clock: runClock, stopPause: stopPause, inlineIdle: 0.3, timeline: files.timeline)
    }

    override func setUpFolder() throws {
        try """
        let knock
        export default {
          async knock(input, env) {
            await env.cache.set("knocked", input.by)
            return new Promise((resolve, reject) => { knock = { resolve, reject } })
          },
          async hang() {
            return new Promise(() => {})
          },
          async open(input) {
            knock.resolve({ who: input.who })
          },
          async shut() {
            knock.reject(Object.assign(new Error("The door stayed shut."), { code: 4 }))
          },
        }
        """.writeInline(to: spots.spotFile("door", extension: "js"), toml: """
        title = 'Door'
        [actions.knock]
        timeout = '1h'
        inputs.by = 'text'
        outputs.who = 'text'
        [actions.hang]
        [actions.open]
        inputs.who = 'text'
        [actions.shut]
        """)
    }

    private func door(_ words: String...) async throws -> CommandAnswer {
        try await callApp(["spot", "run", "door"] + words)
    }

    private func knock(by name: String) async throws -> Task<CommandAnswer, Error> {
        let knock = Task { try await self.door("knock", "by=\(name)") }
        try await wait("the knock") { self.model.runs.cache.read("knocked", of: "door")?.value == name }
        return knock
    }

    func testACallOfAnActionWithATimeoutOutlivesTheIdleAndAnswersWhenALaterCallSettlesItsPromise() async throws {
        takeCalls()
        let knock = try await knock(by: "Bob")

        let hang = try await door("hang")
        XCTAssertEqual(hang.errors, "hang of Door waits for a promise that nothing settles, so Openspot ended it.\n")

        let open = try await door("open", "who=Ann")
        XCTAssertEqual(open.code, 0, open.errors)
        let answer = try await knock.value
        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(Frame(text: answer.output).outputs, [.init(key: "who", value: "Ann")])
    }

    func testAnErrorWithACodeEndsTheCallWithThatExitCode() async throws {
        takeCalls()
        let knock = try await knock(by: "Bob")

        _ = try await door("shut")

        let answer = try await knock.value
        XCTAssertEqual(answer.code, 4)
        XCTAssertEqual(answer.errors, "The door stayed shut.\n")
    }

    func testACallThatOutlivesItsTimeoutEndsAsTimedOut() async throws {
        takeCalls()
        let knock = try await knock(by: "Bob")
        try await wait("the timeout") { self.clock.hasTimer(dueIn: 3600) }

        clock.advance(by: 3600)

        let answer = try await knock.value
        XCTAssertEqual(answer.code, 5)
    }

    func testAPressOnAJavaScriptSpotWaitsForTheTimeoutOfItsActionAndNoLonger() async throws {
        await model.reload()
        let run = try XCTUnwrap(model.runsByID["door"])
        run.run(CommandAction(id: "knock", title: "Knock"), item: nil)
        try await wait("the timeout") { self.clock.hasTimer(dueIn: 3600) }

        clock.advance(by: 3000)
        XCTAssertEqual(run.calls.map(\.handler), ["knock"])
        clock.advance(by: 601)

        try await wait("the end at the timeout") { run.calls.isEmpty }
    }
}
