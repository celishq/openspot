import XCTest
@testable import OpenspotCore

@MainActor
final class SpotRunsInlineTests: SpotRunsCase {
    private func inline(_ name: String = "script", toml: String, _ body: String) throws {
        let url = folder.spotFile(name, extension: "js")
        try "\(body)\n".writeInline(to: url, toml: toml)
    }

    private func answering() throws {
        try inline(toml: "[on]\nsearch = true", """
        export default {
          search({ "openspot.query": text }) {
            if (text === "12") { const end = Date.now() + 300; while (Date.now() < end) {} }
            return `item=${text}\\ntitle=Is ${text}\\ndetail=search\\n`
          },
          press({ "openspot.item": item }) { return `item=${item}\\ntitle=Is ${item}\\ndetail=press\\n` },
        }
        """)
    }

    func testAFastInlineSpotAnswersInTheTurnOfTheText() async throws {
        runs(frameWait: .seconds(10))
        try answering()
        let sheet = try sheet()
        sheet.answer("1")
        try await wait("the loaded script") { sheet.answers.map(\.run) == ["1"] }

        sheet.answer("7")

        XCTAssertEqual(sheet.answers.map(\.run), ["7"])
        XCTAssertEqual(sheet.answers.first?.subtitle, "search")
        XCTAssertFalse(sheet.isAnswering)
    }

    func testAnInlineCallThatEndedLeavesMemory() async throws {
        runs(frameWait: .nanoseconds(0))
        let sheet = try searching(after: 100)
        sheet.show(event: .sheet)
        try await wait("the rows") { sheet.list.shown.map(\.run) == ["a", "b"] }
        sheet.search("zz")
        weak var call = try XCTUnwrap(sheet.calls.last)

        try await wait("the answer") { sheet.list.shown.map(\.title) == ["Found zz"] }

        try await wait("the end of the call in memory") { call == nil }
    }

    func testAnAnsweredSearchNoLongerAsks() async throws {
        runs(frameWait: .nanoseconds(0))
        let sheet = try searching(after: 100)
        sheet.show(event: .sheet)
        try await wait("the rows") { sheet.list.shown.map(\.run) == ["a", "b"] }
        sheet.search("zz")
        XCTAssertTrue(sheet.isShowing)

        try await wait("the answer") { sheet.list.shown.map(\.title) == ["Found zz"] }

        XCTAssertFalse(sheet.isShowing)
    }

    func testASpotThatTurnsInlineAsksAtOnceThoughItsOldScriptStillRuns() async throws {
        let old = try script(body: "sleep 30")
        let sheet = try sheet()
        sheet.show()
        XCTAssertTrue(sheet.isShowing)
        try FileManager.default.removeItem(at: old)
        try inline(toml: "", "export default { show() { return 'title=New' } }")

        _ = try scanned()

        XCTAssertFalse(sheet.isShowing)
    }

    private func searching(after busy: Int = 0) throws -> SpotRun {
        try inline(toml: "\(TestSpot.sheet)\n\"openspot.sheet.text\" = true", """
        export default {
          show() { return "item=a\\ntitle=Alpha\\n\\nitem=b\\ntitle=Beta\\n" },
          "openspot.sheet.text"({ "openspot.value": value }) {
            const end = Date.now() + \(busy); while (Date.now() < end) {}
            return `item=found\\ntitle=Found ${value}\\n`
          },
        }
        """)
        return try sheet()
    }

    func testAnInlineSheetSearchLandsInTheTurnOfTheTextWithNoPause() async throws {
        runs(frameWait: .seconds(10))
        let sheet = try searching()
        sheet.show(event: .sheet)
        try await wait("the rows") { sheet.list.shown.map(\.run) == ["a", "b"] }

        sheet.search("zz")

        XCTAssertEqual(sheet.list.shown.map(\.title), ["Found zz"])
    }

    func testASlowInlineSheetSearchKeepsTheRowsUntilItsAnswerAndNarrowsNothing() async throws {
        let sheet = try searching(after: 300)
        sheet.show(event: .sheet)
        try await wait("the rows") { sheet.list.shown.map(\.run) == ["a", "b"] }

        sheet.search("Be")

        XCTAssertEqual(sheet.list.shown.map(\.run), ["a", "b"])
        XCTAssertFalse(sheet.list.isSearching)
        try await wait("the answer") { sheet.list.shown.map(\.title) == ["Found Be"] }
    }

    private func slowAnswering(_ names: [String]) throws -> [SpotRun] {
        let body = """
        export default {
          search({ "openspot.query": text }) {
            if (text === "12") { const end = Date.now() + 300; while (Date.now() < end) {} }
            return `item=${text}\\ntitle=Is ${text}\\n`
          },
        }
        """
        for name in names { try inline(name, toml: "[on]\nsearch = true", body) }
        _ = try scanned()
        return names.compactMap { runs.byID[$0] }
    }

    func testAnInlineSpotGetsTheEventAndTheSettingsInItsInput() async throws {
        try inline(toml: "[settings]\ncity = { type = 'text' }", """
        export default {
          show({ "openspot.event": event }, env) { return `item=a\\ntitle=${event} ${env.settings.city}\\n` },
        }
        """)
        let sheet = try sheet()
        runs.take(settings: [KeptSetting(spot: "script", key: "city", value: "Paris")])

        sheet.show(need: .change)

        try await wait("the show") { sheet.list.all.first?.title == "openspot.spot.change Paris" }
    }

    func testThreeSlowInlineSpotsShareOneWaitForTheirAnswers() async throws {
        runs(frameWait: .milliseconds(200))
        let spotRuns = try slowAnswering(["a", "b", "c"])
        runs.raise(.query("1"))
        try await wait("the loaded scripts") { spotRuns.allSatisfy { $0.answers.map(\.run) == ["1"] } }
        runs.raise(.query("7"))
        XCTAssertTrue(spotRuns.allSatisfy { $0.answers.map(\.run) == ["7"] })
        let waits = runs.meter.frameWaits

        runs.raise(.query("12"))

        XCTAssertEqual(runs.meter.frameWaits - waits, 1)
        try await wait("the slow answers") { spotRuns.allSatisfy { $0.answers.map(\.run) == ["12"] } }
    }

    func testTheWaitForTheAnswersStartsAfterTheTextReachesEachSpot() async throws {
        let spotRuns = try slowAnswering((1...30).map { "s\($0)" })
        let waits = runs.meter.frameWaits
        let sent = runs.meter.inlineSends

        runs.raise(.query("12"))

        XCTAssertEqual(runs.meter.frameWaits - waits, 1)
        XCTAssertEqual(runs.meter.frameWaitSends - sent, 30)
        try await wait("the slow answers") { spotRuns.allSatisfy { $0.answers.map(\.run) == ["12"] } }
    }

    func testASlowInlineSpotKeepsTheLastRowsUntilItsAnswerLandsInALaterTurn() async throws {
        try answering()
        let sheet = try sheet()
        sheet.answer("1")
        try await wait("the loaded script") { sheet.answers.map(\.run) == ["1"] }

        sheet.answer("12")

        XCTAssertEqual(sheet.answers.map(\.run), ["1"])
        XCTAssertTrue(sheet.isAnswering)
        try await wait("the slow answer") { sheet.answers.map(\.run) == ["12"] }
        XCTAssertFalse(sheet.isAnswering)
    }

    func testANewerTextDropsTheAnswerOfASlowOlderOne() async throws {
        try answering()
        let sheet = try sheet()
        var ended: [String] = []
        runs.onCall = { record in ended.append(record.input ?? "") }

        sheet.answer("12")
        sheet.answer("123")

        try await wait("the newest answer") { sheet.answers.map(\.run) == ["123"] }
        try await wait("the end of each text") { ended.count == 2 }
        XCTAssertEqual(sheet.answers.map(\.run), ["123"])
    }

    func testANewerTextDropsTheAnswerOfAnOlderOneThatWaitsOnACommand() async throws {
        try fakeOpenspot("sleep 0.3\necho v")
        try inline(toml: "[on]\nsearch = true", """
        export default {
          async search({ "openspot.query": text }, env) {
            if (text === "12") await env.version()
            return `item=${text}\\ntitle=Is ${text}\\n`
          },
        }
        """)
        let sheet = try sheet()
        var ended: [String] = []
        runs.onCall = { record in ended.append(record.input ?? "") }

        sheet.answer("12")
        sheet.answer("123")

        try await wait("the newest answer") { sheet.answers.map(\.run) == ["123"] }
        try await wait("the end of each text") { ended.count == 2 }
        XCTAssertEqual(sheet.answers.map(\.run), ["123"])
    }

    func testAPickRunsItsOpenFunctionWithTheRow() async throws {
        try inline(toml: "[on]\nsearch = true", """
        export default {
          search({ "openspot.query": text }) { return `item=${text}\\ntitle=${text}\\n` },
          press({ "openspot.item": item }) { return `item=picked\\ntitle=Picked ${item}\\n` },
        }
        """)
        let sheet = try sheet()
        let frames = FrameLog(sheet)

        sheet.pick(SpotItem(title: "5", run: "5"))

        try await wait("the frame of the pick") { frames.last == "item=picked\ntitle=Picked 5\n" }
    }

    func testAThrownErrorIsTheFailureOfTheCall() async throws {
        try inline(toml: "", "export default { show() { throw new Error('No sky today') } }")
        let (sheet, told) = try toldSheet()

        sheet.open {}

        try await wait("the failure") { told().contains { $0.contains("No sky today") } }
    }

    func testAnAnswerThatARescanDropsEndsSoAPickNeedNotWait() async throws {
        try answering()
        let sheet = try sheet()
        sheet.answer("12")
        sheet.answer("123")

        try answering()
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(60)], ofItemAtPath: path("script.spot/script.js"))
        _ = try scanned()

        try await wait("the end of the dropped answer") { !sheet.isAnswering }
    }

    func testACallAfterAnEditOfTheFileRunsTheNewCodeOnceTheScanSeesIt() async throws {
        try inline(toml: "[on]\nsearch = true", "export default { search() { return 'item=a\\ntitle=Old' } }")
        let sheet = try sheet()
        sheet.answer("1")
        try await wait("the old answer") { sheet.answers.map(\.title) == ["Old"] }

        try inline(toml: "[on]\nsearch = true", "export default { search() { return 'item=a\\ntitle=New' } }")
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(60)], ofItemAtPath: path("script.spot/script.js"))
        _ = try scanned()
        sheet.answer("2")

        try await wait("the new answer") { sheet.answers.map(\.title) == ["New"] }
    }

    private func counting() throws {
        try inline(toml: "", "let n = 0\nexport default { show() { n += 1; return `item=n\\ntitle=${n}\\n` }, asked() { n += 1; return true } }")
    }

    func testAHookAndACallOfOneSpotShareOneLoadedScript() async throws {
        try counting()
        let sheet = try sheet()
        sheet.show(need: .change)
        try await wait("the first call") { sheet.reading.value?.title == "1" }

        let said = await withCheckedContinuation { waiting in
            if let now = runs.answer("asked", of: sheet.spot, card: "", origin: "", later: { waiting.resume(returning: !$0.isEmpty) }) { waiting.resume(returning: !now.isEmpty) }
        }
        sheet.show(need: .change)

        XCTAssertTrue(said)
        try await wait("the count of the one script") { sheet.reading.value?.title == "3" }
    }

    func testACallReadsNoDateOfTheFileAndTheScriptLoadsAgainWhenTheScanSeesAChange() async throws {
        try counting()
        let sheet = try sheet()
        sheet.show(need: .change)
        try await wait("the first call") { sheet.reading.value?.title == "1" }
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(60)], ofItemAtPath: path("script.spot/script.js"))

        sheet.show(need: .change)
        try await wait("the second call of the same script") { sheet.reading.value?.title == "2" }
        _ = try scanned()
        sheet.show(need: .change)

        try await wait("the first call of the script that loaded again") { sheet.reading.value?.title == "1" }
    }

    func testAnAnswerOfBlocksWritesAValueWithANewLineAndAKeyLineAsOneValue() async throws {
        try inline(toml: "title = 'Script'", "export default { show() { return [{ item: 'a', title: 'one\\n\\ntext=x\\nvalue=x', hides: ['x', 'y'], none: null }, { item: 'b', checked: true }] } }")
        let spot = try XCTUnwrap(try scanned().scripts.first)

        let text = try await runs.answer(of: spot, "show", limit: 60)

        let items = Frame(text: text).items
        XCTAssertEqual(items.map(\.run), ["a", "b"], text)
        XCTAssertEqual(items.first?.title, "one\n\ntext=x\nvalue=x")
        XCTAssertEqual(items.first?.hides, ["x", "y"])
        XCTAssertEqual(items.last?.isOn, true)
    }

    func testAnAnswerOfNestedBlocksPrintsEachChildAfterItsParentWithItsParentsId() async throws {
        try inline(toml: "title = 'Script'", """
        export default { show() { return [
          { frame: "" },
          { box: "row", class: "flex-row", children: [{ text: "left", value: "L" }, { box: "inner", children: [{ text: "deep", value: "D" }] }] },
          { text: "flat", parent: "row", value: "F" },
        ] } }
        """)
        let spot = try XCTUnwrap(try scanned().scripts.first)

        let text = try await runs.answer(of: spot, "show", limit: 60)

        XCTAssertEqual(text, "frame=\n\nbox=row\nclass=flex-row\n\ntext=left\nparent=row\nvalue=L\n\nbox=inner\nparent=row\n\ntext=deep\nparent=inner\nvalue=D\n\ntext=flat\nparent=row\nvalue=F\n")
    }

    func testANestedBlockThatNamesItsOwnParentFailsTheCall() async throws {
        try inline(toml: "title = 'Script'", #"export default { show() { return [{ box: "row", children: [{ text: "x", parent: "other" }] }] } }"#)
        let spot = try XCTUnwrap(try scanned().scripts.first)

        do {
            let text = try await runs.answer(of: spot, "show", limit: 60)
            XCTFail("the run returned \(text)")
        } catch SpotError.failed(_, let reason, _) {
            XCTAssertTrue(reason.contains("Block `x` is inside `row`"), reason)
        }
    }

    private func runs(limit: TimeInterval = 10, idle: TimeInterval = 30, frameWait: DispatchTimeInterval = .milliseconds(2), log: CallLog? = nil) {
        runs.quit()
        runs = SpotRuns(showLimit: limit, clock: clock.value, stopPause: 0.2, inlineIdle: idle, frameWait: frameWait, log: log)
    }

    func testAnEndlessLoopFailsAsTooSlowAndTheSpotAnswersItsNextCall() async throws {
        runs(limit: 0.5)
        try inline(toml: "", """
        export default {
          show({ "openspot.event": event }) {
            if (event === "openspot.sheet.open") while (true) {}
            return "item=a\\ntitle=A\\n"
          },
        }
        """)
        let (sheet, told) = try toldSheet()
        sheet.open {}
        try await wait("the failure") { told().contains { $0.contains("took too long, so Openspot stopped it.") } }

        sheet.show(need: .change)

        try await wait("the next answer") { sheet.list.shown.map(\.run) == ["a"] }
    }

    private func fakeOpenspot(_ body: String, runLimit: TimeInterval = SpotRuns.runLimit) throws {
        let bin = folder.appendingPathComponent("bin")
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        try "#!/bin/sh\n\(body)\n".writeScript(to: bin.appendingPathComponent("openspot"))
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = "\(bin.path):\(environment["PATH"] ?? "/usr/bin:/bin")"
        runs.quit()
        runs = SpotRuns(environment: environment, showLimit: 0.5, runLimit: runLimit, clock: clock.value, stopPause: 0.2)
    }

    private func callingSpot() throws -> Spot {
        try inline(toml: "", "const solve = (_, env) => env.version()\nexport default { save: solve, show: solve }")
        return try XCTUnwrap(try scanned().scripts.first)
    }

    func testAWorkCallHasNoLimitOfAReadAndWaitsForItsCommand() async throws {
        try fakeOpenspot("sleep 1\nprintf 'toast=Saved\\n'")
        let script = runs.script(of: try callingSpot())
        defer { script.end() }
        let call = InlineCall(arguments: ["save"])

        script.send(call)

        guard case .frame(let text) = await call.outcome() else { return XCTFail("the work call failed") }
        XCTAssertEqual(text, "toast=Saved")
    }

    func testTheScriptLoadsAtItsFirstCallAndLetsGoAfterItsIdleTime() async throws {
        runs(idle: 0.3)
        try answering()
        let sheet = try sheet()
        let isLoaded = { self.runs.loaded["script"]?.script.isRunning == true }
        XCTAssertFalse(isLoaded())

        sheet.answer("1")

        try await wait("the answer") { sheet.answers.map(\.run) == ["1"] }
        XCTAssertTrue(isLoaded())
        try await wait("the idle end") { !isLoaded() }
        sheet.answer("7")
        try await wait("the answer after the idle end") { sheet.answers.map(\.run) == ["7"] }
    }

    func testATimedScriptKeepsItsContextPastItsIdleTimeUntilItsNextRead() async throws {
        runs(idle: 0.1)
        try inline(toml: "[on]\nevery = 60", "export default { show() { return 'item=n\\ntitle=3\\n' } }")
        try inline("other", toml: "", "export default { show() { return 'item=n\\ntitle=4\\n' } }")
        let sheet = try sheet()
        let other = try XCTUnwrap(runs.byID["other"])
        let isLoaded = { (id: String) in self.runs.loaded[id]?.script.isRunning == true }

        sheet.show(need: .change)
        other.show(need: .change)
        try await wait("the values") { sheet.reading.value?.title == "3" && other.reading.value?.title == "4" }
        try await wait("the idle end of the spot with no clock") { !isLoaded("other") }

        XCTAssertTrue(isLoaded("script"))
    }

    func testEachCallGoesInTheCallLogWithItsArgumentsStdinAndFailure() async throws {
        let log = CallLog(folder: folder.appendingPathComponent("logs"))
        runs(log: log)
        try inline(toml: "", "export default { save() { throw new Error('No sky today') }, show() { return 'item=a\\n' } }")
        let (sheet, told) = try toldSheet()
        sheet.open {}
        try await wait("the rows") { sheet.list.shown.count == 1 }

        sheet.run(CommandAction(id: "save", title: "Save"), item: nil)

        try await wait("the failure") { !told().isEmpty }
        try await wait("the record") { log.text(of: "script").contains("No sky today") }
        XCTAssertTrue(log.text(of: "script").contains(" · show · exit 0"), log.text(of: "script"))
        XCTAssertTrue(log.text(of: "script").contains(" · save · "), log.text(of: "script"))
    }

    func testTheCPUTimeOfItsThreadCountsInItsUsage() async throws {
        try inline(toml: "", "export default { show() { let x = 0; for (let i = 0; i < 1e7; i++) { x = (x * 31 + i) % 1000003 } return 'item=a\\n' } }")
        let sheet = try sheet()
        sheet.open {}

        try await wait("the rows") { sheet.list.shown.count == 1 }
        XCTAssertGreaterThan(runs.usage.counts["script"]?.cost.cpu ?? 0, 0.1)
    }

    func testARunWithALimitStopsWaitingForAFunctionThatRunsTooLong() async throws {
        try inline(toml: "", "export default { show() { const end = Date.now() + 2000; while (Date.now() < end) {} } }")
        let spot = try XCTUnwrap(try scanned().scripts.first)

        do {
            _ = try await runs.answer(of: spot, ScriptEntry.show.name, limit: 0.2)
            XCTFail("the run returned")
        } catch {
            XCTAssertEqual(error as? SpotError, .timedOut)
        }
    }

    func testAPressEndsAtItsLimitWithTheCommandItWaitsFor() async throws {
        try fakeOpenspot("echo $$ > '\(path("child"))'\nexec sleep 60", runLimit: 0.5)
        _ = try callingSpot()
        let (sheet, told) = try toldSheet()

        sheet.run(CommandAction(id: "save", title: "Save"), item: nil)
        let child = try await pid("child")

        try await wait("the failure") { told().contains { $0.contains("took too long, so Openspot stopped it.") } }
        try await wait("the end of the command") { kill(child, 0) != 0 && sheet.calls.isEmpty }
    }

    func testAStoppedPressEndsTheCommandItWaitsFor() async throws {
        try fakeOpenspot("echo $$ > '\(path("child"))'\nexec sleep 60")
        _ = try callingSpot()
        let sheet = try sheet()
        sheet.run(CommandAction(id: "save", title: "Save"), item: nil)
        let child = try await pid("child")

        sheet.stop(try XCTUnwrap(sheet.calls.first))

        try await wait("the end of the command") { kill(child, 0) != 0 }
    }

    func testATerminalRunOfAJavaScriptSpotEndsAtItsLimitWithTheCommandItWaitsFor() async throws {
        try fakeOpenspot("echo $$ > '\(path("child"))'\nexec sleep 600")
        let spot = try callingSpot()
        let run = TerminalRun(spot: spot, handler: "save", input: nil, inputs: [], settings: [], chosen: [:], callers: runs.callers, environment: runs.environment, folder: folder, clock: clock.value, runs: runs)
        let end = Task { await run.start { _ in } }
        let child = try await pid("child")

        clock.advance(by: SpotRuns.runLimit + 1)

        let code = await end.value.code
        XCTAssertEqual(code, 5)
        try await wait("the end of the command") { kill(child, 0) != 0 }
    }

    func testAnEndedCallMakesNoCommandAndTheNextChangeInTurnRuns() async throws {
        try fakeOpenspot("echo \"$*\" >> '\(path("made"))'\n[ -f '\(path("made-once"))' ] && exit 0\ntouch '\(path("made-once"))'\nexec sleep 60", runLimit: 0.5)
        try inline(toml: "", "export default { save: (_, env) => openspot.inTurn(async () => { await env.version(); await env.version(); return 'toast=Saved\\n' }) }")
        let (sheet, told) = try toldSheet()
        sheet.run(CommandAction(id: "save", title: "Save"), item: nil)
        try await wait("the failure") { told().contains { $0.contains("took too long, so Openspot stopped it.") } }

        sheet.run(CommandAction(id: "save", title: "Save"), item: nil)

        try await wait("the end of the next press") { sheet.calls.isEmpty && self.log("made").count == 3 }
    }
}
