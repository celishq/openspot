import XCTest
@testable import OpenspotCore

@MainActor
final class CallLinkTests: SpotRunsCase {
    private var config: URL!
    private var elsewhere: URL!
    private var client: URL!

    override func setUp() async throws {
        try await super.setUp()
        config = try temporaryFolder(named: "rc-\(UUID().uuidString.prefix(8))")
        elsewhere = try temporaryFolder(named: "rc-\(UUID().uuidString.prefix(8))")
        client = folder.appendingPathComponent("A.app/Contents/Helpers/openspot")
        try BuiltClient.copy(to: client)
        runs.api = served(CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": config.path]), app: FakeRunningApp(), runs: runs))
    }

    private var tone: String? {
        ConfigFile(url: config.appendingPathComponent("config.toml")).read().setting("tone", of: "script")
    }

    private func call(_ words: String) -> String {
        "OPENSPOT_CONFIG='\(elsewhere.path)' '\(client.path)' \(words)"
    }

    private func press() async throws {
        _ = try scanned()
        let run = try XCTUnwrap(runs.byID["script"])
        run.pressCard()
        try await wait("the end of the call") { self.log("done").count == 1 }
        try await allEnded()
        try await wait("the end of the call in the sheet") { run.calls.isEmpty }
    }

    func testACallOfASpotReachesTheAppThatRanItWhateverItsConfigVariableNames() async throws {
        try script(toml: TestSpot.command, "\(call("setting set tone warm")) 2> '\(path("errors"))'; echo $? >> '\(path("done"))'")

        try await press()

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(tone, "warm")
    }

    func testTwoCallsAtOnceInOneRunEachGetTheirOwnAnswer() async throws {
        try script(toml: TestSpot.command, "printf '2\\n' | \(call("cache set one")) 2>> '\(path("errors"))'; printf '42\\n' | \(call("cache set two")) 2>> '\(path("errors"))'; \(call("cache get one")) > '\(path("one"))' & \(call("cache get two")) > '\(path("two"))'; wait; echo 0 >> '\(path("done"))'")

        try await press()

        XCTAssertEqual(log("one"), ["2"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(log("two"), ["42"])
    }

    func testEachShellPassesTheLinkOnToItsChildren() async throws {
        for shell in ["/bin/bash", "/bin/zsh", "/bin/sh"] {
            try? FileManager.default.removeItem(atPath: path("done"))
            try? FileManager.default.removeItem(at: config.appendingPathComponent("config.toml"))
            try script(toml: TestSpot.command, "\(shell) -c \"\(call("setting set tone \(URL(fileURLWithPath: shell).lastPathComponent)").replacingOccurrences(of: "\"", with: "\\\""))\"; echo $? >> '\(path("done"))'")

            try await press()

            XCTAssertEqual(log("done"), ["0"], shell)
            XCTAssertEqual(tone, URL(fileURLWithPath: shell).lastPathComponent)
        }
    }

    func testACallOfASandboxedSpotStillReachesItsApp() async throws {
        try script(toml: "uses = { spots = '' }\n\(TestSpot.command)", "\(call("setting set tone careful")) 2> '\(path("errors"))'; echo $? >> '\(path("done"))'")

        try await press()

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(tone, "careful")
    }

    func testALinkFromAProcessOutsideTheRunsGroupIsRefused() async throws {
        let socket = try XCTUnwrap(CommandSocket(folder: config, api: try XCTUnwrap(runs.api)))
        defer { socket.close() }
        try script(toml: TestSpot.command, "env > '\(path("env"))'; echo 0 >> '\(path("done"))'; \(untilRelease)")
        _ = try scanned()
        try XCTUnwrap(runs.byID["script"]).pressCard()
        try await wait("the environment of the run") { self.log("done").count == 1 }
        var environment = Dictionary(uniqueKeysWithValues: log("env").compactMap { line -> (String, String)? in
            guard let equals = line.firstIndex(of: "=") else { return nil }
            return (String(line[..<equals]), String(line[line.index(after: equals)...]))
        })
        environment["OPENSPOT_CONFIG"] = config.path

        let outside = Process()
        outside.executableURL = client
        outside.arguments = ["setting", "set", "tone", "stolen"]
        outside.environment = environment
        outside.standardOutput = FileHandle.nullDevice
        outside.standardError = FileHandle.nullDevice
        try outside.run()
        try await wait("the end of the outside call") { !outside.isRunning }
        openGate()
        try await allEnded()

        XCTAssertNotEqual(outside.terminationStatus, 0)
        XCTAssertNotEqual(tone, "stolen")
    }

    func testAChildInAGroupOfItsOwnReachesItsAppThroughTheLink() async throws {
        try script(toml: TestSpot.command, "perl -e 'setpgrp(0, 0); exec @ARGV' /bin/sh -c \"\(call("setting set tone linked")) 2> '\(path("errors"))'\"; echo $? >> '\(path("done"))'")

        try await press()

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(tone, "linked")
    }

    func testAChildStartedWithFoundationsProcessReachesItsApp() async throws {
        let standIn = Bundle(for: Self.self).bundleURL.deletingLastPathComponent().appendingPathComponent("OpenspotStandIn")
        try script(toml: TestSpot.command, "OPENSPOT_CONFIG='\(elsewhere.path)' '\(standIn.path)' process '\(client.path)' setting set tone foundation 2> '\(path("errors"))'; echo $? >> '\(path("done"))'")

        try await press()

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(tone, "foundation")
    }

    func testALinkIsRefusedAfterItsRunEnds() async throws {
        try script(toml: TestSpot.command, "printf %s \"$OPENSPOT_LINK\" > '\(path("link"))'; echo 0 >> '\(path("done"))'")
        try await press()
        let link = try String(contentsOfFile: path("link"), encoding: .utf8)

        let late = Process()
        late.executableURL = client
        late.arguments = ["setting", "set", "tone", "late"]
        late.environment = ["OPENSPOT_LINK": link, "OPENSPOT_CONFIG": elsewhere.path, "PATH": "/usr/bin:/bin"]
        late.standardOutput = FileHandle.nullDevice
        late.standardError = FileHandle.nullDevice
        try late.run()
        try await wait("the end of the late call") { !late.isRunning }

        XCTAssertNotEqual(late.terminationStatus, 0)
        XCTAssertNil(tone)
    }

    func testTheLinkOfAServedCallIsRefusedOnceItsCallEndsThoughItsProcessRuns() async throws {
        let go = CommandAction(id: "go", title: "Go", scope: .spot)
        let late = CommandAction(id: "late", title: "Late", scope: .spot)
        try script(toml: "[actions.go]\ntitle = 'Go'\n[actions.late]\ntitle = 'Late'", """
        PATH='\(client.deletingLastPathComponent().path)':$PATH
        . "$OPENSPOT_SH"
        main() {
          case "$1" in
            go) printf %s "$OPENSPOT_LINK" > '\(path("link"))' ;;
            late)
              OPENSPOT_LINK="$(cat '\(path("link"))')" \(call("setting set tone stale")) 2>> '\(path("errors"))'; echo $? >> '\(path("codes"))'
              \(call("setting set tone own")) 2>> '\(path("errors"))'; echo $? >> '\(path("codes"))' ;;
          esac
          printf 'out=\\n'
        }
        openspot_calls main "$@"
        """)
        let sheet = try sheet()
        sheet.run(go, item: nil)
        try await wait("the server") { sheet.serving != nil && sheet.calls.isEmpty }
        let first = try String(contentsOfFile: path("link"), encoding: .utf8)
        sheet.run(go, item: nil)
        try await wait("the served call") { sheet.calls.isEmpty && (try? String(contentsOfFile: self.path("link"), encoding: .utf8)) != first }

        sheet.run(late, item: nil)

        try await wait("both calls of the late word") { self.log("codes").count == 2 }
        XCTAssertNotEqual(log("codes").first, "0")
        XCTAssertEqual(log("codes").last, "0", log("errors").joined(separator: "\n"))
        XCTAssertEqual(tone, "own")
        sheet.stopProcesses()
        try await allEnded()
    }

    func testAPressGivesItsRightsOnlyUntilTheEndOfItsCallThoughItsProcessGoesOn() async throws {
        mkfifo(path("gate"), 0o600)
        try script(toml: TestSpot.command, """
        \(call("spot open script")) 2>> '\(path("errors"))'; echo $? >> '\(path("codes"))'
        printf 'out=\\n---\\nend=0\\n---\\n'
        read _ < '\(path("gate"))'
        \(call("spot open script")) 2>> '\(path("errors"))'; echo $? >> '\(path("codes"))'
        \(call("setting set tone own")) 2>> '\(path("errors"))'; echo $? >> '\(path("codes"))'
        """)
        let sheet = try sheet()
        sheet.pressCard()
        try await wait("the end of the press") { self.log("codes") == ["0"] && sheet.calls.isEmpty }

        let gate = try XCTUnwrap(FileHandle(forWritingAtPath: path("gate")))
        gate.write(Data("\n".utf8))
        try gate.close()

        try await wait("the calls after the end") { self.log("codes").count == 3 }
        XCTAssertEqual(log("codes"), ["0", "1", "0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(tone, "own")
        try await allEnded()
    }

    func testARunWhoseProcessNeverStartsKeepsNoGrant() async throws {
        let links = CallLinks()
        let spot = Spot(id: "gone", name: "Gone", url: folder.appendingPathComponent("gone.sh"), dataName: "gone")
        weak var issued: CallLink?
        do {
            let process = ScriptProcess(url: spot.url)
            let link = links.issue(for: spot)
            issued = link
            links.attach(process, to: link)
            do { for try await _ in process.start() {} } catch {}
        }

        try await wait("the end of the grant") { issued == nil }
    }

    func testEachRunIsKnownAsItsOwnSpot() async throws {
        try script("one", toml: "[on]\n'openspot.panel.open' = true", "\(call("setting set tone one")); echo 0 >> '\(path("done"))'")
        try script("two", toml: "[on]\n'openspot.panel.open' = true", "\(call("setting set tone two")); echo 0 >> '\(path("done"))'")
        _ = try scanned()

        runs.panelOpened()

        try await wait("both calls") { self.log("done").count == 2 }
        let kept = ConfigFile(url: config.appendingPathComponent("config.toml")).read()
        XCTAssertEqual(kept.setting("tone", of: "one"), "one")
        XCTAssertEqual(kept.setting("tone", of: "two"), "two")
    }

    func testAnInlineCallIsKnownAsItsSpot() async throws {
        let script = folder.spotFile("script", extension: "js")
        try FileManager.default.createDirectory(at: script.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "export default { async show(input, env) { openspot.call(['setting', 'set', 'tone', 'inline']); return 'text=t\\nvalue=done\\n' } }\n"
            .writeInline(to: script, toml: "")
        let sheet = try sheet()
        runs.panelOpened()

        sheet.open {}

        try await wait("the frame") { sheet.reading.value?.title == "done" }
        XCTAssertEqual(tone, "inline")
    }

    func testAnInlineCallThatRunsInAProcessOfItsOwnIsStillItsSpot() async throws {
        runs.quit()
        let home = try XCTUnwrap(ProcessInfo.processInfo.environment["HOME"], "the test scheme gives a private home")
        let outside = URL(fileURLWithPath: home, isDirectory: true).appendingPathComponent("rc-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: outside) }
        let products = Bundle(for: Self.self).bundleURL.deletingLastPathComponent().path
        runs = runs(environment: ["PATH": "\(products):/usr/bin:/bin", "HOME": home, "OPENSPOT_CONFIG": config.path])
        runs.api = served(CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": config.path]), app: FakeRunningApp(), runs: runs))
        let socket = try XCTUnwrap(CommandSocket(folder: config, api: try XCTUnwrap(runs.api)))
        defer { socket.close() }
        try script("writer", toml: "files = ['~']", "echo a > '\(outside.path)/'\"$1\"")
        let script = folder.spotFile("script", extension: "js")
        try FileManager.default.createDirectory(at: script.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "export default { async show(input, env) { openspot.call(['spot', 'run', 'writer', 'inline']); return 'text=t\\nvalue=done\\n' } }\n"
            .writeInline(to: script, toml: "uses = { spots = '' }")
        let sheet = try sheet()
        runs.panelOpened()

        sheet.open {}

        try await wait("the frame") { sheet.reading.value?.title == "done" }
        XCTAssertFalse(FileManager.default.fileExists(atPath: outside.appendingPathComponent("inline").path))
    }

    func testACallThatAChildSendsAfterItsRunsProgramExitsIsRefused() async throws {
        let socket = try XCTUnwrap(CommandSocket(folder: elsewhere, api: try XCTUnwrap(runs.api)))
        defer { socket.close() }
        try script(toml: TestSpot.command, "( while kill -0 $$ 2>/dev/null; do sleep 0.02; done; \(call("setting set tone late")); echo $? >> '\(path("done"))' ) > /dev/null 2>&1 &")

        _ = try scanned()
        try XCTUnwrap(runs.byID["script"]).pressCard()

        try await wait("the late call") { self.log("done").count == 1 }
        XCTAssertNotEqual(log("done"), ["0"])
        XCTAssertNil(tone)
    }

    func testABurstOfCallsFromOneRunAllReachItsApp() async throws {
        try script(toml: TestSpot.command, "for i in $(seq 64); do ( \(call("setting set tone burst")) 2>> '\(path("errors"))'; echo $? >> '\(path("codes"))' ) & done; wait; echo 0 >> '\(path("done"))'")

        try await press()

        XCTAssertEqual(log("codes").count, 64)
        XCTAssertEqual(Set(log("codes")), ["0"], log("errors").joined(separator: "\n"))
    }
}
