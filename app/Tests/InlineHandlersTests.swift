import XCTest
@testable import OpenspotCore

@MainActor
final class InlineHandlersTests: SpotRunsCase {
    override func setUp() async throws {
        try await super.setUp()
        takeCalls()
    }

    private func inline(_ name: String, toml: String, _ body: String) throws {
        let url = folder.spotFile(name, extension: "js")
        try "\(body)\n".writeInline(to: url, toml: toml)
    }

    private func spot(_ id: String) throws -> Spot {
        try XCTUnwrap(try scanned().scripts.first { $0.id == id })
    }

    func testAHandlerNamedForAnActionGetsItsTypedInputsAndItsSettingsAndAnswersWithItsOutputs() async throws {
        try inline("counter", toml: "[settings]\nstep = { type = 'number', default = '2' }\n[actions.add]\ninputs.n = 'number'\ninputs.tags = '[text]'\noutputs.sum = 'number'\noutputs.kind = 'text'", """
        export default {
          async add({ n, tags }, env) {
            return { sum: n + env.settings.step, kind: `${typeof n} ${tags.length}` }
          },
        }
        """)

        let text = try await runs.answer(of: try spot("counter"), "add", input: "input.n=4\ninput.tags=a\nsetting.step=2\n", limit: 60)

        XCTAssertEqual(Frame(text: text).outputs, [.init(key: "sum", value: "6"), .init(key: "kind", value: "number 1")], text)
    }

    func testAHandlerGetsAnEscapedInputAsItsText() async throws {
        try inline("notes", toml: "[actions.save]\ninputs.note = 'text'", """
        export default {
          async save({ note }) {
            return [{ item: "t", title: note }]
          },
        }
        """)

        let text = try await runs.answer(of: try spot("notes"), "save", input: "input.note=a\\\\b\n", limit: 60)

        XCTAssertEqual(Frame(text: text).items.first?.title, "a\\b", text)
    }

    func testBlocksGivesEachBlockOfAnAnswerAsAnObjectWithItsValuesReadBack() async throws {
        try inline("reader", toml: "[actions.read]\noutputs.blocks = 'text'", #"""
        export default {
          async read() {
            return { blocks: JSON.stringify(openspot.blocks("item=a\ntitle=A\nfile=/x\nfile=/y\n\nitem=b\ntext=two\\nlines\n")) }
          },
        }
        """#)

        let text = try await runs.answer(of: try spot("reader"), "read", input: "", limit: 60)

        let json = try XCTUnwrap(Frame(text: text).outputs.first?.value)
        let blocks = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [NSDictionary])
        XCTAssertEqual(blocks, [["item": "a", "title": "A", "file": ["/x", "/y"]], ["item": "b", "text": "two\nlines"]], text)
    }

    func testHandlersRunABoundActionEmitAnEventAndHearItInAnotherSpot() async throws {
        try script("picker", toml: "[actions.pick]\noutputs.until = 'date'", log: "picker-log", """
        case "$1" in pick) printf 'out=\\nuntil=2026-11-23\\n' ;; esac
        """)
        try script("logger", toml: "[actions.write]\ninputs.line = 'text'", log: "logger-log", """
        case "$1" in write) sed -n 's/^input.line=//p' >> '\(path("heard"))' ;; esac
        """)
        try inline("snoozer", toml: "[actions.snooze]\ninputs.url = 'url'\noutputs.until = 'date'\n[events.snoozed]\nurl = 'url'\nuntil = 'date'\n[bindings]\npicker = { spot = 'picker' }", """
        export default {
          async snooze({ url }, env) {
            const { until } = await env.picker.pick()
            await env.emit("snoozed", { url, until })
            return { until }
          },
        }
        """)
        try inline("listener", toml: "[bindings]\nsnoozer = { spot = 'snoozer' }\nlogger = { spot = 'logger' }\n[on]\n\"snoozer.snoozed\" = true", """
        export default {
          async "snoozer.snoozed"({ url, until }, env) {
            await env.logger.write({ line: `${url} ${until}` })
          },
        }
        """)

        let text = try await runs.answer(of: try spot("snoozer"), "snooze", input: "input.url=https://example.com/a\n", limit: 60)

        XCTAssertEqual(Frame(text: text).outputs, [.init(key: "until", value: "2026-11-23")], text)
        try await wait("the event handler of the listener") { self.log("heard") == ["https://example.com/a 2026-11-23"] }
    }

    func testEnvWritesAnOptionWhereTheUsageOfItsCommandNamesIt() async throws {
        try inline("setter", toml: "uses = { spots = '' }\n[actions.go]\noutputs.said = 'text'", """
        export default {
          async go(input, env) {
            await env.setting.set("tone", "loud", { spot: "other" })
            return { said: await env.setting.get("tone", { spot: "other" }) }
          },
        }
        """)

        let text = try await runs.answer(of: try spot("setter"), "go", limit: 60)

        XCTAssertEqual(Frame(text: text).outputs, [.init(key: "said", value: "loud")], text)
    }

    func testACommandThatFailsOutsideTheAppRejectsWithWhatItPrintedOnStderr() async throws {
        let tools = folder.appendingPathComponent("tools")
        try "#!/bin/sh\necho 'Openspot is not running.' >&2\nexit 2\n".writeScript(to: tools.appendingPathComponent("openspot"))
        try inline("toaster", toml: "[actions.go]\noutputs.said = 'text'", """
        export default {
          async go(input, env) {
            try { await env.notify("Hi") } catch (error) { return { said: error.message } }
          },
        }
        """)
        let bare = SpotRuns(environment: TestEnvironment.values.merging(["PATH": "\(tools.path):/usr/bin:/bin"]) { _, new in new })
        defer { bare.quit() }

        let text = try await bare.answer(of: try spot("toaster"), "go", limit: 60)

        XCTAssertEqual(Frame(text: text).outputs, [.init(key: "said", value: "Openspot is not running.")], text)
    }

    func testEnvNotifyPassesItsOptionsBeforeItsWordsAndSendsAnArrayOfBlocksAsAFrameOnStdin() async throws {
        let tools = folder.appendingPathComponent("tools")
        let bare = SpotRuns(environment: TestEnvironment.values.merging(["PATH": "\(tools.path):/usr/bin:/bin"]) { _, new in new })
        defer { bare.quit() }
        let cases: [(name: String, tool: String, call: String, said: String)] = [
            ("words", "printf '%s|' \"$@\" >&2", #"env.notify("Uploading", { id: "up", action: "go" })"#, "notify|--action|go|--id|up|Uploading|"),
            ("blocks", "printf '%s|' \"$@\" >&2\ncat >&2", #"env.notify([{ frame: "", class: "flex-row" }, { text: "w", value: "Backup" }], { id: "up" })"#, "notify|--id|up|frame=\nclass=flex-row\n\ntext=w\nvalue=Backup"),
            ("nested", "printf '%s|' \"$@\" >&2\ncat >&2", #"env.notify([{ frame: "" }, { box: "b", children: [{ text: "w", value: "Backup" }] }], { id: "up" })"#, "notify|--id|up|frame=\n\nbox=b\n\ntext=w\nparent=b\nvalue=Backup")
        ]

        for (name, tool, call, said) in cases {
            try "#!/bin/sh\n\(tool)\nexit 2\n".writeScript(to: tools.appendingPathComponent("openspot"))
            try inline("toaster-\(name)", toml: "[actions.go]\noutputs.said = 'text'", """
            export default {
              async go(input, env) {
                try { await \(call) } catch (error) { return { said: error.message } }
              },
            }
            """)

            let text = try await bare.answer(of: try spot("toaster-\(name)"), "go", limit: 60)

            XCTAssertEqual(Frame(text: text).outputs, [.init(key: "said", value: said)], name)
        }
    }

    func testEnvOpenTakesADotPathForAFileAndABareWordForASpot() async throws {
        let tools = folder.appendingPathComponent("tools")
        let bare = SpotRuns(environment: TestEnvironment.values.merging(["PATH": "\(tools.path):/usr/bin:/bin"]) { _, new in new })
        defer { bare.quit() }
        try "#!/bin/sh\nprintf '%s|' \"$@\" >&2\nexit 2\n".writeScript(to: tools.appendingPathComponent("openspot"))
        try inline("opener", toml: "[actions.go]\noutputs.file = 'text'\noutputs.spot = 'text'", """
        const said = (call) => call.catch((error) => error.message)
        export default {
          async go(input, env) {
            return { file: await said(env.open("./My List.xml", { reveal: true })), spot: await said(env.open("timer")) }
          },
        }
        """)

        let text = try await bare.answer(of: try spot("opener"), "go", limit: 60)

        XCTAssertEqual(Frame(text: text).outputs, [.init(key: "file", value: "open|./My List.xml|--reveal|"), .init(key: "spot", value: "spot|open|timer|")], text)
    }

    func testEnvWordsGroupAndItemGiveTheBlocksOfTheirComposition() async throws {
        try inline("composer", toml: "[actions.go]", """
        export default {
          go(input, env) {
            return [env.words("song", "Blue", "Coltrane", { parent: "words", class: "menubar:flex" }), env.group("cpu", "CPU", "list"), env.item({ item: "a", parent: "cpu", title: "A" }, "Open"), env.item({ item: "b" })]
          },
        }
        """)

        let text = try await runs.answer(of: try spot("composer"), "go", limit: 60)

        XCTAssertEqual(text, """
        text=song
        parent=words
        class=menubar:flex
        value=Blue

        text=song-detail
        parent=words
        class=font-detail text-secondary
        value=Coltrane

        text=cpu-head
        parent=list
        class=font-section
        value=CPU

        box=cpu
        parent=list

        item=a
        parent=cpu
        title=A

        button=press
        parent=a
        title=Open

        item=b

        """)
    }

    func testAnAnswerCarriesItsOtherSheetsAsArraysOfBlocks() async throws {
        try inline("ranges", toml: "", """
        export default {
          show: () => [{ frame: "", sheet: [[{ frame: "week" }, { box: "list", children: [{ item: "a", title: "A\\nB" }] }], [{ frame: "month" }, { item: "b", title: "B" }]] }, { item: "now", title: "Now" }],
        }
        """)

        let frame = Frame(text: try await runs.answer(of: try spot("ranges"), "show", limit: 60))

        XCTAssertEqual(frame.items.map(\.title), ["Now"])
        XCTAssertEqual(frame.sheets.map(\.route), ["week", "month"])
        XCTAssertEqual(frame.sheets.map { $0.frame.items.map(\.title) }, [["A\nB"], ["B"]])
    }

    func testEnvHandsBytesToACommandAndGivesBytesBackOnlyWhenAsked() async throws {
        listen(CommandAPI(mac: Mac(), places: .test(["HOME": folder.appendingPathComponent("home").path, "OPENSPOT_CONFIG": folder.path]), app: FakeRunningApp(), runs: runs, nouns: CommandNoun.all + [EchoCall.noun]))
        try inline("byter", toml: "[actions.go]\noutputs.said = 'text'", """
        export default {
          async go(input, env) {
            const sent = new Uint8Array(256).map((_, at) => at)
            const whole = await env.echo.bytes({ stdin: sent, bytes: true })
            const text = await env.echo.bytes({ stdin: "héllo" })
            const none = await env.echo.bytes()
            return { said: [whole instanceof Uint8Array, Array.from(whole).join(","), typeof text, text, typeof none, none.length].join("|") }
          },
        }
        """)

        let text = try await runs.answer(of: try spot("byter"), "go", limit: 60)

        XCTAssertEqual(Frame(text: text).outputs, [.init(key: "said", value: ["true", (0...255).map(String.init).joined(separator: ","), "string", "héllo", "string", "0"].joined(separator: "|"))], text)
    }

    func testEnvHoldsEachCommandThatNeedsNoUseAndNoCommandOfAnUndeclaredUse() async throws {
        try inline("summer", toml: "[actions.sum]\noutputs.sum = 'text'\noutputs.kinds = 'text'", """
        export default {
          async sum(input, env) {
            const solved = await env.version()
            return { sum: solved, kinds: `${typeof env.notify} ${typeof env.calendar}` }
          },
        }
        """)

        let text = try await runs.answer(of: try spot("summer"), "sum", limit: 60)

        XCTAssertEqual(Frame(text: text).outputs, [.init(key: "sum", value: (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown")), .init(key: "kinds", value: "function undefined")], text)
    }

    func testThePanelSearchAndAPressCallTheHandlersOfAnInlineSpot() async throws {
        try inline("finder", toml: "[on]\nsearch = true\n\"openspot.sheet.open\" = true", """
        export default {
          search({ "openspot.query": text }) { return `item=${text}\\ntitle=Found ${text}\\n` },
          show() { return "item=a\\ntitle=A\\n" },
          async press({ "openspot.item": item }) { await null; throw new Error(`pressed ${item}`) },
        }
        """)
        _ = try scanned()
        let run = try XCTUnwrap(runs.byID["finder"])

        runs.raise(.query("2+2"))
        try await wait("the answer") { run.answers.map(\.run) == ["2+2"] }
        run.pick(SpotItem(title: "A", run: "a"))

        try await wait("the press") { run.failure.map { "\($0)" }?.contains("pressed a") == true }
    }

    func testAThrowInAHandlerFailsTheCallWithItsMessage() async throws {
        try inline("failing", toml: "[actions.go]", "export default { async go() { await null; throw new Error('No sky today') } }")

        do {
            _ = try await runs.answer(of: try spot("failing"), "go", limit: 60)
            XCTFail("the call did not fail")
        } catch {
            XCTAssertEqual(SpotError.reason(of: error), "No sky today")
        }
    }

    func testABoundActionThatFailsRejectsWithItsMessage() async throws {
        try script("picker", toml: "[actions.pick]\noutputs.until = 'date'", log: "picker-log", "echo 'error=No time left'")
        try inline("asker", toml: "[actions.ask]\noutputs.said = 'text'\n[bindings]\npicker = { spot = 'picker' }", """
        export default {
          async ask(input, env) {
            try { await env.picker.pick() } catch (error) { return { said: error.message } }
            return { said: "no failure" }
          },
        }
        """)

        let text = try await runs.answer(of: try spot("asker"), "ask", limit: 60)

        XCTAssertEqual(Frame(text: text).outputs, [.init(key: "said", value: "No time left")], text)
    }

    private func shortLimit() {
        runs.quit()
        runs = SpotRuns(environment: environment, showLimit: 0.2, clock: clock.value, stopPause: 0.2)
        takeCalls()
    }

    private func outcome(of id: String, _ handler: String) async throws -> InlineCall.Outcome {
        let script = runs.script(of: try spot(id))
        defer { script.end() }
        let call = InlineCall(arguments: [handler])
        script.send(call)
        try await wait("the end of the call") { call.isDone }
        return await call.outcome()
    }

    func testAHandlerThatRunsPastItsLimitAfterAnAwaitIsStopped() async throws {
        shortLimit()
        try inline("spinner", toml: "[actions.spin]", """
        export default {
          async spin() { await null; const end = Date.now() + 60000; while (Date.now() < end) {} return "text=a\\n" },
        }
        """)

        let outcome = try await outcome(of: "spinner", "spin")

        guard case .failed(let error) = outcome else { return XCTFail("the loop was not stopped") }
        XCTAssertEqual(error as? SpotError, .timedOut)
    }

    func testTheTimeAHandlerRunsAddsUpAcrossItsAwaits() async throws {
        shortLimit()
        try script("ticker", toml: "[actions.tick]", log: "ticker-log", "")
        try inline("spinner", toml: "[actions.spin]\n[bindings]\nticker = { spot = 'ticker' }", """
        export default {
          async spin(input, env) {
            let x = 0
            for (let i = 0; i < 8; i++) {
              for (let n = 0; n < 15000000; n++) x = (x + n * 7) % 1000003
              await env.ticker.tick()
            }
            return "text=a\\n"
          },
        }
        """)

        let outcome = try await outcome(of: "spinner", "spin")

        guard case .failed(let error) = outcome else { return XCTFail("the handler ran past its limit") }
        XCTAssertEqual(error as? SpotError, .timedOut)
        XCTAssertLessThan(log("ticker-log").count, 8)
    }

    func testAHandlerThatAwaitsAPromiseThatNothingSettlesFailsAtTheIdleTimeAndLetsGoOfTheThread() async throws {
        runs.quit()
        runs = SpotRuns(environment: environment, clock: clock.value, stopPause: 0.2, inlineIdle: 0.3)
        takeCalls()
        try inline("waiter", toml: "[actions.hang]", "export default {\n  async hang() { await new Promise(() => {}) },\n}")
        let script = runs.script(of: try spot("waiter"))
        defer { script.end() }
        let call = InlineCall(arguments: ["hang"], limit: 10)

        script.send(call)
        let outcome = await call.outcome()

        guard case .failed(let error) = outcome else { return XCTFail("the call did not end") }
        XCTAssertEqual(SpotError.reason(of: error), "hang of Waiter waits for a promise that nothing settles, so Openspot ended it.")
        try await wait("the thread let go") { !script.isRunning }
    }

    func testAWaitInEnvCountsAgainstTheClockLimitOfACallThatOpenspotTimesAsAWhole() async throws {
        try script("picker", toml: "[actions.slow]\noutputs.v = 'text'", log: "picker-log", "[ \"$1\" = slow ] && sleep 1 && printf 'out=\\nv=late\\n'")
        try inline("asker", toml: "[bindings]\npicker = { spot = 'picker' }", "export default {\n  async show(input, env) { const got = await env.picker.slow(); return `text=a\\nvalue=${got.v}\\n` },\n}")
        let asker = try spot("asker")

        do {
            let shown = try await runs.answer(of: asker, ScriptEntry.show.name, limit: 0.3)
            XCTFail("the show outlasted its limit: \(shown)")
        } catch {
            XCTAssertEqual(error as? SpotError, .timedOut)
        }
        let shown = try await runs.answer(of: asker, ScriptEntry.show.name, limit: 10)

        XCTAssertEqual(TextBlock.blocks(in: shown).first?.value("value"), "late")
    }

    func testChangesInTurnLoseNoneAndAFailedOneDoesNotStopTheNext() async throws {
        try inline("tally", toml: "[actions.add]\noutputs.log = 'text'", """
        let count = 0
        const add = async () => {
          const old = count
          await null
          await null
          if (old === 1) { count = 2; throw new Error("no") }
          count = old + 1
          return old
        }
        export default {
          async add() {
            const given = await Promise.all([1, 2, 3].map(() => openspot.inTurn(add).catch((error) => error.message)))
            return { log: `${given.join(" ")} of ${count}` }
          },
        }
        """)

        let text = try await runs.answer(of: try spot("tally"), "add", input: "", limit: 60)

        XCTAssertEqual(Frame(text: text).outputs, [.init(key: "log", value: "0 no 2 of 3")], text)
    }

    func testGapsReadsEachNameOnceAndFillsEachPlace() async throws {
        try inline("gaps", toml: "[actions.read]\noutputs.log = 'text'", """
        export default {
          async read() {
            const gaps = openspot.gaps("{Name}/{date}?{name}&{my key}{1}{ x}")
            const filled = gaps.fill((name, before) => `<${name} ${before.length}>`)
            return { log: [gaps.names.join(), gaps.asked.join(), filled, openspot.gaps("{a}").fill(() => "$&")].join(" | ") }
          },
        }
        """)

        let text = try await runs.answer(of: try spot("gaps"), "read", input: "", limit: 60)

        XCTAssertEqual(Frame(text: text).outputs, [.init(key: "log", value: "Name,date,my key | Name,my key | <name 0>/<date 7>?<name 14>&<my key 21>{1}{ x} | $&")], text)
    }
}
