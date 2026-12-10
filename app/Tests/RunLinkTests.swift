import XCTest
@testable import OpenspotCore

@MainActor
final class RunLinkTests: SpotRunsCase {
    private var config: URL!
    private var socket: CommandSocket?

    override func setUp() async throws {
        try await super.setUp()
        config = try temporaryFolder(named: "rc-\(UUID().uuidString.prefix(8))")
        runs.api = CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": config.path]), app: FakeRunningApp(), runs: runs)
        socket = CommandSocket(folder: config, api: try XCTUnwrap(runs.api))
    }

    override func tearDown() async throws {
        try await super.tearDown()
        socket?.close()
    }

    private var tone: String? {
        ConfigFile(url: config.appendingPathComponent("config.toml")).read().setting("tone", of: "script")
    }

    private func call(_ words: String) -> String {
        "OPENSPOT_CONFIG='\(config.path)' '\(BuiltClient.url.path)' \(words)"
    }

    private func press() async throws {
        _ = try scanned()
        let run = try XCTUnwrap(runs.byID["script"])
        run.pressCard()
        try await wait("the end of the call") { self.log("done").count == 1 }
        try await allEnded()
        try await wait("the end of the call in the sheet") { run.calls.isEmpty }
    }

    func testAChildInAGroupOfItsOwnWithNoVariableHasTheRightsOfItsCall() async throws {
        try script(toml: TestSpot.command, "perl -e 'setpgrp(0, 0); exec @ARGV' /usr/bin/env -i OPENSPOT_CONFIG='\(config.path)' '\(BuiltClient.url.path)' spot open script 2> '\(path("errors"))'; echo $? >> '\(path("done"))'")

        try await press()

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
    }

    func testACommandAfterTheEndOfItsCallHasOnlyTheSpotsOwnRights() async throws {
        try script(body: "[ \"$1\" = press ] || exit 0; printf 'end=0\\n---\\n'; \(untilRelease); \(call("spot open script")) 2> '\(path("errors"))'; echo $? >> '\(path("done"))'")
        let sheet = try sheet()

        sheet.pressCard()
        try await wait("the end of the call") { sheet.calls.isEmpty && sheet.liveActs.count == 1 }
        openGate()

        try await wait("the late command") { self.log("done").count == 1 }
        XCTAssertEqual(log("done"), ["1"])
        XCTAssertTrue(log("errors").joined().contains("open"), log("errors").joined(separator: "\n"))
    }

    func testAChildInAGroupOfItsOwnThatCalledIsStoppedAtTheEndOfItsRun() async throws {
        try script(toml: TestSpot.command, "perl -e 'setpgrp(0, 0); exec @ARGV' /bin/sh -c \"\(call("setting set tone own")) 2> '\(path("errors"))'; echo \\$$ > '\(path("child"))'; exec /bin/sleep 300\" </dev/null >/dev/null 2>&1 &\nwhile [ ! -s '\(path("child"))' ]; do sleep 0.02; done; echo 0 >> '\(path("done"))'")

        try await press()
        let child = try await pid("child")
        addTeardownBlock { kill(child, SIGKILL) }

        XCTAssertEqual(tone, "own", log("errors").joined(separator: "\n"))
        try await wait("the stop of the child") { kill(child, 0) != 0 }
    }

    func testAProgramThatLeavesTheRunThroughLaunchdCallsAsAnOutsiderAndOutlivesTheRun() async throws {
        try script(toml: TestSpot.command, "perl -MPOSIX -e 'fork and exit; POSIX::setsid(); fork and exit; exec @ARGV' /bin/sh -c \"while [ \\$(ps -o ppid= -p \\$$) -ne 1 ]; do sleep 0.02; done; \(call("emit late")) 2> '\(path("errors"))'; echo \\$$ > '\(path("child"))'; exec /bin/sleep 300\" </dev/null >/dev/null 2>&1\nwhile [ ! -s '\(path("child"))' ]; do sleep 0.02; done; echo 0 >> '\(path("done"))'")

        try await press()
        let child = try await pid("child")
        addTeardownBlock { kill(child, SIGKILL) }
        let invariants = RunInvariants(runs: runs, folder: folder)
        try await wait("the end of the run's group") { invariants.groupsLeft().isEmpty }

        XCTAssertEqual(log("errors"), ["`openspot emit` runs only in a run of a spot."])
        XCTAssertEqual(kill(child, 0), 0)
    }

    func testTwoCallsAtOnceInOneRunEachGetTheirOwnAnswer() async throws {
        try script(toml: TestSpot.command, "printf '2\\n' | \(call("cache set one")) 2>> '\(path("errors"))'; printf '42\\n' | \(call("cache set two")) 2>> '\(path("errors"))'; \(call("cache get one")) > '\(path("one"))' & \(call("cache get two")) > '\(path("two"))'; wait; echo 0 >> '\(path("done"))'")

        try await press()

        XCTAssertEqual(log("one"), ["2"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(log("two"), ["42"])
    }

    func testACallFromAChildOfEachShellIsItsSpot() async throws {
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

    func testAProcessOutsideTheRunWithTheRunsWholeEnvironmentIsNotTheSpot() async throws {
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
        outside.executableURL = BuiltClient.url
        outside.arguments = ["setting", "set", "tone", "stolen"]
        outside.environment = environment
        outside.standardOutput = FileHandle.nullDevice
        outside.standardError = FileHandle.nullDevice
        try outside.run()
        try await wait("the end of the outside call") { !outside.isRunning }
        openGate()
        try await allEnded()

        XCTAssertNotEqual(tone, "stolen")
    }

    func testAChildInAGroupOfItsOwnIsStillItsSpotWhileItsRunLives() async throws {
        try script(toml: TestSpot.command, "perl -e 'setpgrp(0, 0); exec @ARGV' /bin/sh -c \"\(call("setting set tone linked"))\" 2> '\(path("errors"))'; echo $? >> '\(path("done"))'")

        try await press()

        XCTAssertEqual(log("done"), ["0"], log("errors").joined(separator: "\n"))
        XCTAssertEqual(tone, "linked")
    }

    func testTheLinkEndsWithTheRun() async throws {
        try script(toml: TestSpot.command, "( \(untilRelease); \(call("setting set tone late")); echo $? >> '\(path("late"))' ) > /dev/null 2>&1 & echo $! > '\(path("child"))'; echo 0 >> '\(path("done"))'")
        try await press()
        try await allEnded()
        let child = try await pid("child")

        try await wait("the stop of the child left by the program") { kill(child, 0) != 0 }
        openGate()

        XCTAssertEqual(log("late"), [])
        XCTAssertNil(tone)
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
        runs.api = CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": config.path]), app: FakeRunningApp(), runs: runs)
        socket?.close()
        socket = CommandSocket(folder: config, api: try XCTUnwrap(runs.api))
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

    func testACallThatAChildOfTheRunSendsReachesItsAppAsTheSpot() async throws {
        try script(toml: TestSpot.command, "( \(call("setting set tone late")); echo $? >> '\(path("done"))' ) > /dev/null 2>&1 &\nwait")

        _ = try scanned()
        try XCTUnwrap(runs.byID["script"]).pressCard()

        try await wait("the late call") { self.log("done").count == 1 }
        XCTAssertEqual(log("done"), ["0"])
        XCTAssertEqual(tone, "late")
    }

    func testABurstOfCallsFromOneRunAllReachItsApp() async throws {
        try script(toml: TestSpot.command, "for i in $(seq 64); do ( \(call("setting set tone burst")) 2>> '\(path("errors"))'; echo $? >> '\(path("codes"))' ) & done; wait; echo 0 >> '\(path("done"))'")

        try await press()

        XCTAssertEqual(log("codes").count, 64)
        XCTAssertEqual(Set(log("codes")), ["0"], log("errors").joined(separator: "\n"))
    }
}
