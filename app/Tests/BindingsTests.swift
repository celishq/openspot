import XCTest
@testable import OpenspotCore

@MainActor
final class BindingsTests: SpotRunsCase {
    private var client: URL!

    override func setUp() async throws {
        try await super.setUp()
        client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try BuiltClient.copy(to: client)
        takeCalls()
    }

    private func picker(_ body: String = "") throws {
        try script("picker", toml: "[actions.pick]\ninputs.when = 'text'\noutputs.until = 'text'", log: "picker-log", """
        case "$1" in
          pick) w=$(sed -n 's/^input.when=//p'); printf 'out=\\nuntil=%s-later\\n' "$w" ;;
        esac
        \(body)
        """)
    }

    private func asker(binds: String = "picker = { spot = 'picker' }", _ words: String) throws {
        try script("asker", toml: "\(TestSpot.command)\n[bindings]\n\(binds)", log: "asker-log", "'\(client.path)' \(words) > '\(path("out"))' 2> '\(path("errors"))'; echo $? >> '\(path("done"))'")
    }

    private func press() async throws {
        _ = try scanned()
        let asker = try XCTUnwrap(runs.byID["asker"])
        asker.pressCard()
        try await wait("the end of the run") { self.log("done").count == 1 && asker.calls.isEmpty }
    }

    func testABindingIsReadAndAWrongOneFailsTheLoadWithALineThatNamesIt() throws {
        let spots = try temporaryFolder()
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("snooze"), toml: "[bindings]\npicker = { spot = 'time-picker' }")
        try "#!/bin/sh\n".writeScript(to: spots.spotFile("broken"), toml: "[bindings]\npicker = { id = 'time-picker' }")

        let scan = try SpotsFolder(url: spots).scan()

        XCTAssertEqual(scan.spots.first { $0.id == "snooze" }?.bindings.map(\.line), ["picker: time-picker"])
        XCTAssertEqual(scan.refused.map(\.reason), ["Broken cannot load: spot.toml: [bindings] picker needs the ID of a spot, such as picker = { spot = \"time-picker\" }."])
    }

    func testARunThroughABindingThatTheSpotDoesNotDeclareExits2() async throws {
        try picker()
        try asker("run nope.pick when=now")

        try await press()

        XCTAssertEqual(log("done"), ["2"])
        XCTAssertEqual(log("errors"), ["Asker has no binding nope. Add it to the [bindings] of its spot.toml, such as nope = { spot = \"<id>\" }."])
    }

    func testARunThroughABindingToASpotThatIsNotInstalledFailsWithALineThatNamesIt() async throws {
        try asker(binds: "picker = { spot = 'time-picker' }", "run picker.pick when=now")

        try await press()

        XCTAssertEqual(log("done"), ["1"])
        XCTAssertEqual(log("errors"), ["Asker binds picker to the spot time-picker, which is not installed. Install time-picker, or remove picker from the [bindings] of its spot.toml."])
    }

    func testARunThatTheBoundSpotAnswersAtOncePrintsItsValues() async throws {
        try picker()
        try asker("run picker.pick when=now")

        try await press()

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(log("out"), ["out=", "until=now-later"])
        XCTAssertEqual(log("picker-log"), ["pick"])
    }

    func testARunWhoseActionFailsGivesItsCallerTheMessageAndTheLink() async throws {
        try script("picker", toml: "[actions.pick]", "printf 'error=Allow it.\\nlink=https://a.b/fix\\n'")
        try asker("run picker.pick")

        try await press()

        XCTAssertEqual(log("done"), ["1"])
        XCTAssertEqual(log("errors"), ["Allow it."])
        XCTAssertEqual(log("out"), ["link=https://a.b/fix"])
    }

    func testARunWithAnInputThatTheActionDoesNotDeclareExits2AndCallsNothing() async throws {
        try picker()
        try asker("run picker.pick count=3")

        try await press()

        XCTAssertEqual(log("done"), ["2"])
        XCTAssertEqual(log("errors"), ["pick has no input count. Its inputs are: when."])
        XCTAssertEqual(log("picker-log"), [])
    }

    func testOutPrintsOneValueAndStdinGivesAnInputWithLines() async throws {
        try picker()
        try asker("run picker.pick --stdin when --out until < '\(path("given"))'")
        try "line one\nline two\n".write(toFile: path("given"), atomically: true, encoding: .utf8)

        try await press()

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(log("out"), ["line one", "line two-later"])
    }

    func testOutOrStdinOfANameTheActionDoesNotDeclareExits2() async throws {
        for words in ["run picker.pick when=now --out colour", "run picker.pick --stdin colour"] {
            try? FileManager.default.removeItem(atPath: path("done"))
            try picker()
            try asker(words)

            try await press()

            XCTAssertEqual(log("done"), ["2"], words)
        }
        XCTAssertEqual(log("picker-log"), [])
    }

    func testARunToAStayingSpotThatWaitsInsideTheCommandOutlastsTheTimeLimitOfItsShow() async throws {
        runs.quit()
        runs = SpotRuns(environment: environment, showLimit: 2, clock: clock.value, stopPause: 0.2)
        takeCalls()
        try script("picker", toml: "stay = true\n[actions.slow]\noutputs.v = 'text'", log: "picker-log", """
        while IFS= read -r line; do
          case "$line" in call=*) call=${line#call=} ;; arg=*) arg=${line#arg=} ;; esac
          [ -n "$line" ] && continue
          case "$arg" in
            slow) touch '\(path("waiting"))'; until [ -f '\(path("gate"))' ]; do sleep 0.05; done; printf 'end=%s\\n\\nout=\\nv=late\\n---\\n' "$call" ;;
            *) printf 'end=%s\\n\\ntext=s\\nvalue=S\\n---\\n' "$call" ;;
          esac
        done
        """)
        try script("asker", toml: "[bindings]\npicker = { spot = 'picker' }\n[on]\n'openspot.panel.open' = true", log: "asker-log", """
        v=$('\(client.path)' run picker.slow --out v 2> '\(path("errors"))'); echo $? >> '\(path("done"))'
        printf 'text=v\\nvalue=%s\\n' "$v"
        """)
        _ = try scanned()

        runs.panelOpened()
        try await wait("the slow run") { self.exists("waiting") }
        clock.advance(by: 3)
        FileManager.default.createFile(atPath: path("gate"), contents: nil)

        try await wait("the end of the show") { self.log("done").count == 1 }
        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        try await wait("the value in the show") { self.runs.byID["asker"]?.rows.all.first?.title == "late" }
    }

    func testAProcessOutsideEachRunCannotRunOrEmit() async throws {
        let config = try temporaryFolder()
        let socket = try XCTUnwrap(CommandSocket(folder: config, api: try XCTUnwrap(runs.api)))
        defer { socket.close() }
        try picker()
        try script("asker", toml: "\(TestSpot.command)\n[bindings]\npicker = { spot = 'picker' }\n[events.asked]\nwhen = 'text'", log: "asker-log", "true")
        _ = try scanned()
        var errors: [String] = []

        for words in [["run", "picker.pick", "when=now"], ["emit", "asked", "when=now"]] {
            let process = ScriptProcess(url: client, arguments: words, limit: 60, base: ["OPENSPOT_CONFIG": config.path, "PATH": "/usr/bin:/bin"])
            do {
                for try await _ in process.start() {}
                XCTFail("\(words[0]) ran outside a run")
            } catch SpotError.failed(let code, let line, _) {
                XCTAssertEqual(code, 2)
                errors.append(line)
            }
        }

        XCTAssertEqual(errors, ["`openspot run` runs only in a run of a spot.", "`openspot emit` runs only in a run of a spot."])
        XCTAssertEqual(log("picker-log"), [])
    }
}
