import os
import XCTest
@testable import OpenspotCore

@MainActor
final class SpotServeTests: SpotRunsCase {
    private let go = CommandAction(id: "go", title: "Go", scope: .spot)

    override func setUp() async throws {
        try await super.setUp()
        let client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try BuiltClient.copy(to: client)
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = client.deletingLastPathComponent().path + ":/usr/bin:/bin"
        runs = runs(environment: environment)
        takeCalls()
        menuBar = ["script"]
    }

    override func tearDown() async throws {
        try await super.tearDown()
        let servers = pids().joined(separator: "|")
        guard !servers.isEmpty else { return }
        try await wait("no mark of a call left", asking: {
            let found = try? await ScriptProcess.output(url: URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", "/usr/bin/pgrep -f '^/bin/sleep 999999 0\\.(\(servers)) ' || true"], limit: 30)
            return found?.isEmpty == true
        })
    }

    @discardableResult
    private func serving(toml: String = "[actions.go]\ntitle = 'Go'", _ answer: String = "") throws -> URL {
        try script(toml: toml, """
        . "$OPENSPOT_SH"
        main() {
          echo "$1" >> '\(path("words"))'
          case "$1" in
            show) printf 'item=a\\ntitle=A\\n' ;;
            go) printf 'out=\\n' ;;
            openspot.panel.away) exit 0 ;;
          esac
          \(answer)
        }
        openspot_calls main "$@"
        """)
    }

    private func pids() -> [String] {
        log("pids")
    }

    private func served(_ sheet: SpotRun) async throws {
        sheet.run(go, item: nil)
        try await wait("the first word and its server") { sheet.serving != nil && self.log("words") == ["go"] }
    }

    func testAServerTakesEachLaterWordInItsOneProcess() async throws {
        try serving()
        let sheet = try sheet()
        try await served(sheet)

        sheet.run(go, item: nil)
        sheet.run(go, item: nil)

        try await wait("the served calls") { self.log("words") == ["go", "go", "go"] && sheet.calls.isEmpty }
        XCTAssertEqual(pids().count, 1)
    }

    func testWorkersOverTheLimitLeaveTheServerServing() async throws {
        try serving()
        let sheet = try sheet()
        try await served(sheet)
        let server = try XCTUnwrap(sheet.serving)

        for _ in 0...SpotRun.processLimit {
            sheet.hold(SpotProcess(script: ScriptProcess(url: URL(fileURLWithPath: "/bin/sleep"), arguments: ["30"]), link: CallLink(spot: sheet.spot), first: nil, title: "Work"))
        }

        XCTAssertTrue(sheet.serving === server)
        sheet.run(go, item: nil)
        try await wait("the served word") { self.log("words") == ["go", "go"] && sheet.calls.isEmpty }
    }

    func testAWordRightAfterTheFirstEndsReachesTheServerThoughItsCallsCommandIsSlowToConnect() async throws {
        let tools = folder.appendingPathComponent("slow")
        let client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        mkfifo(path("gate"), 0o600)
        try "#!/bin/sh\nif [ \"$1\" = calls ]; then : > '\(path("waiting"))'; read _ < '\(path("gate"))'; fi\nexec '\(client.path)' \"$@\"\n".writeScript(to: tools.appendingPathComponent("openspot"))
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = tools.path + ":/usr/bin:/bin"
        runs.quit()
        runs = runs(environment: environment)
        takeCalls()
        try serving()
        let sheet = try sheet()

        sheet.run(go, item: nil)
        try await wait("the calls command at its gate") { self.exists("waiting") }
        let gate = try XCTUnwrap(FileHandle(forWritingAtPath: path("gate")))
        gate.write(Data("\n".utf8))
        try gate.close()
        try await wait("the end of the first word") { self.log("words") == ["go"] && sheet.calls.isEmpty }
        sheet.run(go, item: nil)

        try await wait("the second word") { self.log("words") == ["go", "go"] && sheet.calls.isEmpty }
        XCTAssertEqual(pids().count, 1)
    }

    func testAWordAfterItsServerEndedStartsANewProcessThoughTheServeCommandHasNotReturnedYet() async throws {
        try serving()
        let sheet = try sheet()
        try await served(sheet)

        try XCTUnwrap(sheet.serving?.server).end()
        sheet.run(go, item: nil)

        try await wait("a new process") { self.pids().count == 2 && self.log("words") == ["go", "go"] }
    }

    func testAStopOfTheServerEndsItAndTheNextWordStartsTheProgramAgain() async throws {
        try serving()
        let sheet = try sheet()
        try await served(sheet)

        sheet.stop(try XCTUnwrap(sheet.processes.first(where: \.isAct)))
        try await wait("the end of the server") { sheet.serving == nil && sheet.processes.isEmpty }
        sheet.run(go, item: nil)

        try await wait("a new process") { self.pids().count == 2 && self.log("words") == ["go", "go"] }
    }

    private func answering(_ answer: String) throws {
        try script(toml: "[actions.go]\ntitle = 'Go'", """
        openspot calls </dev/null 2>/dev/null | {
          read -r ready
          printf '\\n---\\nend=\\n---\\n'
          while IFS= read -r line; do
            case $line in
              call=*) id=${line#call=} ;;
              '') [ -z "$id" ] || { \(answer); id=; } ;;
            esac
          done
        }
        """)
    }

    func testAServedCallThatEndsBeforeTheFirstWordEndsLeavesTheFirstWordOpen() async throws {
        try script(toml: "[actions.go]\ntitle = 'Go'", """
        openspot calls </dev/null 2>/dev/null | {
          read -r ready
          while IFS= read -r line; do
            case $line in
              call=*) id=${line#call=} ;;
              '') [ -z "$id" ] || { printf 'call=%s\\n\\nframe=\\ntitle=Served\\n---\\nend=%s\\n---\\n' "$id" "$id"; \(untilRelease); printf 'frame=\\ntitle=First\\n---\\nend=\\n---\\n'; id=; } ;;
            esac
          done
        }
        """)
        let sheet = try sheet()
        sheet.run(go, item: nil)
        let first = try XCTUnwrap(sheet.calls.first)
        try await wait("the server") { sheet.serving != nil }

        sheet.run(go, item: nil)

        try await wait("the end of the served call alone") { sheet.calls.count == 1 && sheet.calls.first === first }
        openGate()
        try await wait("the end of the first word") { sheet.calls.isEmpty }
    }

    func testAnAnswerThatEndsInItsOwnFrameEndsItsCall() async throws {
        try answering("printf 'call=%s\\n\\nout=\\n\\nend=%s\\n---\\n' \"$id\" \"$id\"")
        let sheet = try sheet()
        sheet.run(go, item: nil)
        try await wait("the server") { sheet.serving != nil && sheet.calls.isEmpty }

        sheet.run(go, item: nil)

        try await wait("the end of the served call") { sheet.calls.isEmpty }
        XCTAssertNotNil(sheet.serving)
        XCTAssertEqual(pids().count, 1)
    }

    func testAServedCallFailsWhenItsCallsCommandEndsBeforeItsAnswer() async throws {
        try script(toml: "[actions.go]\ntitle = 'Go'", """
        openspot calls </dev/null 2>/dev/null | {
          read -r ready
          printf '\\n---\\nend=\\n---\\n'
          while IFS= read -r line; do
            case $line in
              call=*) /usr/bin/pkill -P $$ -f 'openspot calls' ;;
            esac
          done
        }
        \(untilRelease)
        """)
        let sheet = try sheet()
        sheet.run(go, item: nil)
        try await wait("the server") { sheet.serving != nil && sheet.calls.isEmpty }
        XCTAssertNil(sheet.failure)

        sheet.run(go, item: nil)

        try await wait("the failure of the served call") { sheet.calls.isEmpty && sheet.failure != nil }
        openGate()
    }

    func testARunThatOpenspotStoppedReadingBeforeItsFirstWordEndedCannotServe() async throws {
        try script(toml: "[actions.go]\ntitle = 'Go'", """
        \(untilRelease)
        openspot calls </dev/null >/dev/null 2>'\(path("errors"))'
        echo $? > '\(path("code"))'
        """)
        let sheet = try sheet()
        sheet.run(go, item: nil)
        let first = try XCTUnwrap(sheet.calls.first)
        try await wait("the process") { !self.log("pids").isEmpty }

        sheet.cancel(first)
        openGate()

        try await wait("the refusal") { self.log("code") == ["2"] }
        XCTAssertNil(sheet.serving)
        XCTAssertFalse(log("errors").isEmpty)
    }

    func testAFrameTaggedWithItsCallGoesToThatCallAlone() async throws {
        try answering("printf 'call=%s\\n\\nframe=\\ntitle=Copying\\ndetail=one\\n---\\nframe=\\ntitle=Card\\ndetail=two\\n---\\nend=%s\\n---\\n' \"$id\" \"$id\"")
        let sheet = try sheet()
        sheet.run(go, item: nil)
        try await wait("the server") { sheet.serving != nil && sheet.calls.isEmpty }

        sheet.run(go, item: nil)
        let served = try XCTUnwrap(sheet.calls.first)

        try await wait("the end of the served call") { sheet.calls.isEmpty }
        XCTAssertEqual(served.status?.detail, "one")
    }

    func testAFrameOrAnEndOfAnUnknownCallIsDropped() async throws {
        try answering("printf 'call=99\\n\\nframe=\\ntitle=Lost\\n---\\nend=99\\n---\\ncall=%s\\n\\nout=\\n\\nend=%s\\n---\\n' \"$id\" \"$id\"")
        let sheet = try sheet()
        sheet.run(go, item: nil)
        try await wait("the server") { sheet.serving != nil && sheet.calls.isEmpty }

        sheet.run(go, item: nil)

        try await wait("the end of the served call") { sheet.calls.isEmpty }
        XCTAssertNotEqual(sheet.state.title, "Lost")
        XCTAssertNotNil(sheet.serving)
    }

    func testAQuitOfOpenspotEndsTheServerAndItsServeCommand() async throws {
        try serving()
        let sheet = try sheet()
        try await served(sheet)
        let server = try await pid("pids")

        runs.quit()

        try await wait("the end of the server") { kill(server, 0) != 0 }
        try await wait("the end of its serve command") { kill(-server, 0) != 0 }
    }

    func testAChangeOfItsFileStopsTheServer() async throws {
        try serving()
        let sheet = try sheet()
        try await served(sheet)
        let first = try await pid("pids")

        try serving("true")
        _ = try scanned()

        try await wait("the end of the old server") { kill(first, 0) != 0 && sheet.serving == nil }
        sheet.run(go, item: nil)
        try await wait("a new process") { self.pids().count == 2 }
    }

    func testAChangeOfItsFileEndsTheCallsCommandOfTheServerThoughItRunsInAGroupOfItsOwn() async throws {
        let body = """
        printf 'out=\\n'
        /usr/bin/perl -e 'setpgrp(0, 0); print STDERR "$$\\n"; exec @ARGV' openspot calls 2>> '\(path("calls"))' | { IFS= read -r _; printf '\\n---\\nend=\\n---\\n'; /bin/cat >/dev/null; }
        """
        try script(toml: "[actions.go]\ntitle = 'Go'", body)
        let sheet = try sheet()
        sheet.run(go, item: nil)
        try await wait("the server") { sheet.serving != nil }
        let calls = try await pid("calls")

        try script(toml: "[actions.go]\ntitle = 'Go'", body + "\ntrue")
        _ = try scanned()

        try await wait("the end of its calls command") { kill(calls, 0) != 0 }
    }

    func testEachCallOfAServerKeepsItsOwnReasonThoughALaterCallComesWhileItRuns() async throws {
        try script(toml: "[actions.go]\ntitle = 'Go'", """
        . "$OPENSPOT_SH"
        main() {
          echo "$1" >> '\(path("words"))'
          case "$1" in
            go)
              if [ -f '\(path("served"))' ]; then
                \(untilRelease)
                if printf hi | openspot file write note; then echo wrote >> '\(path("result"))'; else echo refused >> '\(path("result"))'; fi
              fi
              touch '\(path("served"))'
              printf 'out=\\n' ;;
            show) printf 'item=a\\ntitle=A\\n' ;;
          esac
        }
        openspot_calls main "$@"
        """)
        let sheet = try sheet()
        try await served(sheet)
        sheet.run(go, item: nil)
        try await wait("the second go") { self.log("words") == ["go", "go"] }

        sheet.show()
        try await wait("the read sent to the server") { sheet.calls.contains { $0.handler == ScriptEntry.show.name } }
        openGate()

        try await wait("the write") { !self.log("result").isEmpty }
        XCTAssertEqual(log("result"), ["wrote"])
    }

    func testTwoCallsOfAServerThatOverlapKeepTheRightsOfEach() async throws {
        try script(toml: "[actions.go]\ntitle = 'Go'", """
        . "$OPENSPOT_SH"
        main() {
          write() { if printf hi | openspot file write "$1"; then echo "$1 wrote" >> '\(path("result"))'; else echo "$1 refused" >> '\(path("result"))'; fi; }
          case "$1" in
            go)
              if [ -f '\(path("served"))' ]; then
                \(untilRelease)
                write act
              fi
              touch '\(path("served"))'
              printf 'out=\\n' ;;
            show)
              write read
              printf 'item=a\\ntitle=A\\n' ;;
          esac
        }
        openspot_calls main "$@"
        """)
        let sheet = try sheet()
        sheet.run(go, item: nil)
        try await wait("the server") { sheet.serving != nil && sheet.calls.isEmpty }
        sheet.run(go, item: nil)
        sheet.show()
        try await wait("the act and the read open at once") { sheet.calls.count == 2 }

        openGate()

        try await wait("the act and the read") { self.log("result").count == 2 }
        XCTAssertEqual(log("result"), ["act wrote", "read refused"])
    }

    func testAServerThatFailsThreeTimesInAMinuteStartsNoMoreUntilItsFileChanges() async throws {
        try serving("if [ \"$1\" = go ] && [ $(wc -l < '\(path("words"))') -gt 1 ]; then exit 3; fi")
        let sheet = try sheet()
        var told: [String] = []
        sheet.onReport = { if case .toast(let note) = $0 { told.append(note.words) } }

        for round in 1...3 {
            sheet.run(go, item: nil)
            try await wait("server \(round)") { sheet.serving != nil }
            sheet.run(go, item: nil)
            try await wait("the failure of server \(round)") { sheet.serving == nil && sheet.processes.isEmpty }
            try FileManager.default.removeItem(atPath: path("words"))
        }
        try await wait("the toast") { told.contains { $0.contains("failed 3 times in one minute") } }
        sheet.run(go, item: nil)

        XCTAssertEqual(pids().count, 3)
        XCTAssertTrue(sheet.calls.isEmpty)
    }

    func testASpotThatFailsAfterItsEndThreeTimesWithNoServerRunsAgain() async throws {
        try script(toml: "[actions.go]\ntitle = 'Go'", "printf 'out=\\n---\\nend=\\n---\\n'\nexit 3")
        let sheet = try sheet()

        for round in 1...3 {
            sheet.run(go, item: nil)
            try await wait("the failure of run \(round)") { self.pids().count == round && sheet.processes.isEmpty }
        }
        sheet.run(go, item: nil)

        try await wait("a fourth run") { self.pids().count == 4 }
    }

    func testARunKeepsAtMostItsLimitOfLiveProcessesAndStopsTheOldest() async throws {
        try script(toml: "[actions.go]\ntitle = 'Go'", "printf 'out=\\n---\\nend=\\n---\\n'\n\(untilRelease)")
        let sheet = try sheet()

        for _ in 0..<SpotRun.processLimit { sheet.run(go, item: nil) }
        try await wait("each process past its call") { self.pids().count == SpotRun.processLimit && sheet.calls.isEmpty }
        let oldest = try XCTUnwrap(sheet.processes.first?.script)

        sheet.run(go, item: nil)

        try await wait("the stop of the oldest") { !oldest.isRunning && sheet.processes.count == SpotRun.processLimit && self.pids().count == SpotRun.processLimit + 1 }
        openGate()
        try await allEnded()
    }

    func testARunKeepsAtMostItsLimitOfOpenCallsAndStopsTheOldest() async throws {
        try serving(toml: "[actions.go]\ntitle = 'Go'", "[ -f '\(path("served"))' ] && \(untilRelease); touch '\(path("served"))'")
        let sheet = try sheet()
        try await served(sheet)

        for _ in 0...SpotRun.callLimit { sheet.run(go, item: nil) }

        XCTAssertEqual(sheet.calls.count, SpotRun.callLimit)
        openGate()
        try await wait("the end of each call") { sheet.calls.isEmpty }
    }

    func testAServerKeepsAtMostItsLimitOfOpenCallsAndStopsTheOldest() async throws {
        let sent = OSAllocatedUnfairLock<[String]>(initialState: [])
        let server = SpotServer(send: { line in sent.withLock { $0.append(line) } })
        let oldest = server.open(Message("go")).stream

        for _ in 0..<SpotServer.pendingLimit { _ = server.open(Message("go")) }

        for try await _ in oldest {}
        XCTAssertEqual(sent.withLock { $0.filter { $0.hasPrefix("stop=") } }, [Message.stopBlock(id: 1)])
        server.end()
    }

    func testASpotThatHearsTheLaunchServesFromIt() async throws {
        menuBar = []
        try serving(toml: "[on]\n\"openspot.app.launch\" = true")
        let sheet = try sheet()

        runs.launched()

        try await wait("the server from launch") { sheet.serving != nil && self.log("words").last == EventName.appLaunch }
    }

    func testAChangeOfItsFileStartsAServerFromTheLaunchAgainAtOnce() async throws {
        menuBar = []
        try serving(toml: "[on]\n\"openspot.app.launch\" = true")
        let sheet = try sheet()
        runs.launched()
        try await wait("the server from launch") { sheet.serving != nil }
        let first = try await pid("pids")

        try serving(toml: "[on]\n\"openspot.app.launch\" = true", "true")
        _ = try scanned()

        try await wait("a new server") { kill(first, 0) != 0 && self.pids().count == 2 && sheet.serving != nil }
        XCTAssertEqual(log("words"), [EventName.appLaunch, EventName.appLaunch])
    }

    func testAReadThatANewerReadReplacesStopsSoItNeverServesAndALaterWordIsAnswered() async throws {
        try script(toml: "[on]\n\"openspot.sheet.text\" = true\n[actions.go]\ntitle = 'Go'", """
        . "$OPENSPOT_SH"
        main() {
          echo "$1 $(value openspot.value)" >> '\(path("words"))'
          case "$1" in
            openspot.sheet.text)
              gate='\(path("gate"))-'$(value openspot.value)
              n=0; while [ ! -f "$gate" ] && [ $n -lt 1500 ]; do sleep 0.02; n=$((n + 1)); done
              printf 'item=a\\ntitle=A\\n' ;;
            go) printf 'out=\\n' ;;
          esac
        }
        openspot_calls main "$@"
        """)
        let sheet = try sheet()
        sheet.search("a")
        try await wait("the older read") { self.log("words") == ["openspot.sheet.text a"] }
        let older = try await pid("pids")

        sheet.search("ab")
        try await wait("the newer read") { self.log("words").count == 2 }
        FileManager.default.createFile(atPath: path("gate") + "-a", contents: Data())
        try await wait("the end of the older read") { kill(older, 0) != 0 || sheet.serving != nil }
        FileManager.default.createFile(atPath: path("gate") + "-ab", contents: Data())
        try await wait("the server") { sheet.serving != nil && sheet.calls.isEmpty }
        sheet.run(go, item: nil)

        try await wait("the answer to go") { self.log("words").contains("go ") && sheet.calls.isEmpty }
    }

    func testAServerThatStartsWhileNothingShowsItHearsSoAtOnce() async throws {
        menuBar = []
        try serving()
        let sheet = try sheet()

        sheet.run(go, item: nil)

        try await wait("the away word and the end of the server") { self.log("words") == ["go", EventName.panelAway] && sheet.serving == nil }
    }

    func testAServerHearsWhenNothingShowsItAndMayEnd() async throws {
        menuBar = []
        try serving(toml: "places = ['card']\n[on]\n\"openspot.panel.open\" = true")
        let sheet = try sheet()
        runs.take(panel: ["script"])
        runs.panelOpened()
        try await wait("the server of the panel past its first word") { sheet.serving != nil && sheet.calls.isEmpty }

        runs.panelClosed()

        try await wait("the end of the server") { sheet.serving == nil && self.log("words").last == EventName.panelAway }
        try await allEnded()
    }
}
