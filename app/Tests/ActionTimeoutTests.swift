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

    private func started(_ name: String, handler: String) async throws -> SpotRun {
        await model.reload()
        let run = try XCTUnwrap(model.runsByID[name])
        run.run(CommandAction(id: handler, title: "Ring"), item: nil)
        try await wait("the start of \(handler)") { self.log("rings").count == 1 && !run.link.isAsking }
        return run
    }

    private func bell(_ toml: String, stays: Bool = false) throws {
        guard stays else {
            try script("bell", toml: "title = 'Bell'\n\(toml)", "case \"$1\" in ring) echo ring >> '\(path("rings"))'; exec sleep 600 ;; esac")
            return
        }
        try script("bell", toml: "title = 'Bell'\nstay = true\n\(toml)", """
        while IFS= read -r line; do
          case "$line" in
            call=*) id=${line#call=}; name= ;;
            arg=*) name=${line#arg=} ;;
            stop=*) echo stop >> '\(path("stops"))'; name=stop ;;
            '')
              case "$name" in
                ring) echo ring >> '\(path("rings"))' ;;
                show) printf 'text=x\\nvalue=Bell\\n\\nend=%s\\n---\\n' "$id" ;;
              esac
              name= ;;
          esac
        done
        """)
    }

    func testAPressOnASpotThatStaysWaitsForTheTimeoutOfItsAction() async throws {
        try bell("[actions.ring]\ntimeout = '1h'", stays: true)
        let run = try await started("bell", handler: "ring")
        try await wait("the timeout") { self.clock.isSleeping(for: 3600) }

        clock.advance(by: 3000)
        XCTAssertEqual(run.calls.map(\.handler), ["ring"])
        clock.advance(by: 601)

        try await wait("the end at the timeout") { run.calls.isEmpty }
    }

    func testARunOfAnotherSpotOnASpotThatStaysEndsAtTheTimeoutOfItsAction() async throws {
        try bell("[actions.ring]\ntimeout = '1h'", stays: true)
        await model.reload()
        let run = try XCTUnwrap(model.runsByID["bell"])
        let ring = Task { try await run.answer(to: Message("ring"), key: "run:ring", chain: ["asker"]) }
        try await wait("the ring") { self.log("rings").count == 1 && !run.link.isAsking }
        try await wait("the timeout") { self.clock.isSleeping(for: 3600) }

        clock.advance(by: 3601)

        do {
            _ = try await ring.value
            XCTFail("the run outlived its timeout")
        } catch {
            XCTAssertEqual(error as? SpotError, .timedOut)
        }
    }

    func testATerminalRunOfAProgramEndsAtTheTimeoutOfItsActionWithCode5() async throws {
        try bell("[actions.ring]\ntimeout = '1h'")
        takeCalls()
        let ring = Task { try await self.callApp(["spot", "run", "bell", "ring"]) }
        try await wait("the ring") { self.log("rings").count == 1 }
        try await wait("the timeout") { self.clock.hasTimer(dueIn: 3600) }

        clock.advance(by: 3601)

        let answer = try await ring.value
        XCTAssertEqual(answer.code, 5, answer.errors)
    }

    func testATerminalRunOfAnActionWithNoTimeoutEndsAfterASilenceOf60Seconds() async throws {
        try bell("[actions.ring]")
        takeCalls()
        let ring = Task { try await self.callApp(["spot", "run", "bell", "ring"]) }
        try await wait("the ring") { self.log("rings").count == 1 }
        try await wait("the limit") { self.clock.hasTimer(dueIn: 60) }

        clock.advance(by: 61)

        let answer = try await ring.value
        XCTAssertEqual(answer.code, 5, answer.errors)
    }

    func testATimeoutLimitsTheWholeRunOfAProgramThatSaysItWaits() async throws {
        try script("bell", toml: "title = 'Bell'\n[actions.ring]\ntimeout = '1h'", "case \"$1\" in ring) echo ring >> '\(path("rings"))'; printf 'title=Waiting\\n---\\n'; exec sleep 600 ;; esac")
        let run = try await started("bell", handler: "ring")
        try await wait("the words of the wait") { run.calls.first?.heard == 1 }

        clock.advance(by: 3500)
        XCTAssertEqual(run.calls.count, 1)
        clock.advance(by: 101)

        try await wait("the end at the timeout") { run.calls.isEmpty }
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
