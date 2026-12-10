import XCTest
@testable import OpenspotCore

@MainActor
final class ScriptProcessTests: XCTestCase {
    private nonisolated static let stopPause: TimeInterval = 0.2

    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder()
    }

    private func writeSpot(_ name: String, _ body: String) throws -> Spot {
        let url = folder.appendingPathComponent(name)
        try body.writeScript(to: url)
        return Spot(id: name, name: name, url: url)
    }

    func testRunningScriptsHoldNoThreadEach() async throws {
        let spot = try writeSpot("stays.sh", "#!/bin/sh\nprintf 'frame=\\ntitle=A\\n---\\n'\nexec sleep 30\n")
        let before = Self.threadCount()
        var processes: [ScriptProcess] = []
        for _ in 0..<16 {
            let process = ScriptProcess(url: spot.url, mode: .stays, stopPause: Self.stopPause)
            var frames = process.start().makeAsyncIterator()
            _ = try await frames.next()
            processes.append(process)
        }

        let during = Self.threadCount()
        processes.forEach { $0.stop() }
        for process in processes { process.finish(by: Date().addingTimeInterval(5)) }

        XCTAssertLessThan(during - before, 16)
    }

    private static func threadCount() -> Int {
        var list: thread_act_array_t?
        var count: mach_msg_type_number_t = 0
        guard task_threads(mach_task_self_, &list, &count) == KERN_SUCCESS, let list else { return 0 }
        vm_deallocate(mach_task_self_, vm_address_t(bitPattern: list), vm_size_t(Int(count) * MemoryLayout<thread_t>.stride))
        return Int(count)
    }

    func testReturnsWhatTheSpotPrintsForTheArguments() async throws {
        let spot = try writeSpot("echo.sh", "#!/bin/sh\necho \"$1\"\n")

        let output = try await ScriptProcess.output(url: spot.url, arguments: ["hello"], limit: 60)

        XCTAssertEqual(output, "hello\n")
    }

    func testGivesTheInputToTheSpot() async throws {
        let spot = try writeSpot("cat.sh", "#!/bin/sh\ncat\n")

        let output = try await ScriptProcess.output(url: spot.url, input: "line \"one\"\nline two", limit: 60)

        XCTAssertEqual(output, "line \"one\"\nline two")
    }

    func testASpotThatIgnoresALargeInputStillFinishes() async throws {
        let spot = try writeSpot("quiet.sh", "#!/bin/sh\necho done\n")

        let output = try await ScriptProcess.output(url: spot.url, input: String(repeating: "x", count: 500_000), limit: 60)

        XCTAssertEqual(output, "done\n")
    }

    func testARunGetsTheDataFolderAndOpenspotCreatesIt() async throws {
        let config = folder.appendingPathComponent("config")
        let spot = try writeSpot("data.sh", "#!/bin/sh\nprintf %s \"$OPENSPOT_DATA\"\n")
        let data = config.appendingPathComponent("data").path

        let output = try await ScriptProcess.output(url: spot.url, limit: 60, base: ProcessInfo.processInfo.environment.merging(["OPENSPOT_CONFIG": config.path]) { _, new in new })

        XCTAssertEqual(output, data)
        var isFolder: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: data, isDirectory: &isFolder))
        XCTAssertTrue(isFolder.boolValue)
    }

    func testASpotsPathHoldsTheGivenFoldersAndOnlyTheSystemsBeside() {
        let environment = ScriptProcess.environment(base: ["PATH": "/given:/usr/bin", "HOME": folder.path], app: "/A/Openspot.app/Contents/MacOS/Openspot")

        XCTAssertEqual(environment["PATH"], "/A/Openspot.app/Contents/Helpers:/given:/usr/bin:/bin:/usr/sbin:/sbin")
    }

    func testTheLaunchAddsTheFoldersWhereInstallersPutACommandAfterThePathItWasGiven() {
        let path = SearchPath.adding(SearchPath.installs, to: "/usr/local/bin:/usr/bin")

        XCTAssertEqual(path, "/usr/local/bin:/usr/bin:/opt/homebrew/bin")
    }

    func testARunNamesTheConfigOfTheAppAndADataFolderInsideItsData() {
        let config = folder.appendingPathComponent(".config/openspot")
        let cases: [(name: String, dataName: String?, key: String, path: URL)] = [
            ("the config folder of the app", nil, "OPENSPOT_CONFIG", config),
            ("the data folder with no config path", nil, "OPENSPOT_DATA", config.appendingPathComponent("data")),
            ("a data folder of the spot's own", "links", "OPENSPOT_DATA", config.appendingPathComponent("data/links")),
            ("a data folder that stays inside the data of the app", "../../up", "OPENSPOT_DATA", config.appendingPathComponent("data/up"))
        ]

        for test in cases {
            let environment = ScriptProcess.environment(base: ["HOME": folder.path], app: "", dataName: test.dataName)

            XCTAssertEqual(environment[test.key], test.path.path, test.name)
        }
        var isFolder: ObjCBool = false
        XCTAssertTrue(FileManager.default.fileExists(atPath: config.appendingPathComponent("data/links").path, isDirectory: &isFolder))
        XCTAssertTrue(isFolder.boolValue)
    }

    private func exists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: folder.appendingPathComponent(name).path)
    }

    private func path(_ name: String) -> String {
        folder.appendingPathComponent(name).path
    }

    func testAProcessKeepsOnlyTheEndOfALongStderr() async throws {
        let spot = try writeSpot("loud.sh", "#!/bin/sh\ni=0\nwhile [ $i -lt 5000 ]; do echo \"line $i of a log that runs long\" >&2; i=$((i+1)); done\necho 'the end' >&2\n")
        let process = ScriptProcess(url: spot.url, limit: 60)

        for try await _ in process.start() {}

        XCTAssertLessThanOrEqual(process.errors.utf8.count, 2 * 64 * 1024)
        XCTAssertGreaterThan(process.errors.utf8.count, 60 * 1024)
        XCTAssertTrue(process.errors.hasSuffix("line 4999 of a log that runs long\nthe end\n"))
    }

    func testAStopEndsTheStreamAtOnceWithNoError() async throws {
        let spot = try writeSpot("deaf.sh", "#!/bin/sh\ntrap '' TERM\n\(writesPid("script"))\n\(String.longLoop)\n")
        let clock = FakeClock()
        let process = ScriptProcess(url: spot.url, stopPause: Self.stopPause, stopClock: clock.value)
        let frames = process.start()
        try await wait("the start of the script") { self.exists("script") && process.isRunning }

        process.stop()
        for try await _ in frames { XCTFail("no frame") }

        XCTAssertTrue(process.isStopped)
        XCTAssertTrue(process.isRunning)
        clock.advance(by: Self.stopPause)
        try await wait("the end of the script") { !process.isRunning }
    }

    func testAScriptThatCannotStartEndsItsFramesWithTheReason() async throws {
        let process = ScriptProcess(url: folder.appendingPathComponent("missing.sh"), limit: 60)
        let frames = process.start()

        do {
            for try await _ in frames { XCTFail("no frame") }
            XCTFail("no failure")
        } catch {
            XCTAssertFalse(process.isRunning)
        }
    }

    func testAScriptThatCannotStartClosesItsPipesAndEnds() async throws {
        let before = Self.openFileCount()
        var processes: [ScriptProcess] = []
        var times = 0
        for _ in 0..<20 {
            let process = ScriptProcess(url: folder.appendingPathComponent("missing.sh"))
            let ended = expectation(description: "the end")
            process.onExit { _ in ended.fulfill() }
            do { for try await _ in process.start() {} } catch {}
            await fulfillment(of: [ended], timeout: 60)
            times += 1
            processes.append(process)
        }

        XCTAssertEqual(times, 20)
        XCTAssertLessThan(Self.openFileCount() - before, 6)
    }

    func testAMissingScriptFailsAsAMissingFile() async throws {
        let url = folder.appendingPathComponent("missing.sh")

        do {
            _ = try await ScriptProcess.output(url: url)
            XCTFail("no failure")
        } catch let error as CocoaError {
            XCTAssertEqual(error.code, .fileNoSuchFile)
            XCTAssertEqual(error.userInfo[NSFilePathErrorKey] as? String, url.path)
        }
    }

    private static func openFileCount() -> Int {
        (try? FileManager.default.contentsOfDirectory(atPath: "/dev/fd").count) ?? 0
    }

    func testAStopRightAfterTheStartLeavesNoScriptRunning() async throws {
        let spot = try writeSpot("slow.sh", "#!/bin/sh\n\(writesPid("script"))\nsleep 30\n")
        let process = ScriptProcess(url: spot.url, stopPause: Self.stopPause)
        let frames = process.start()

        process.stop()
        for try await _ in frames { XCTFail("no frame") }
        try await wait("the end of the stopped process") { !process.isRunning && !process.needsFinish }

        if exists("script") {
            let script = try await pid("script")
            XCTAssertFalse(runs(script))
        }
    }

    func testAStopReachesEachChildOfTheScript() async throws {
        let spot = try writeSpot("child.sh", "#!/bin/sh\nsh -c \"\(writesPid("child-pid").replacingOccurrences(of: "$$", with: "\\$\\$")); sleep 3; touch '\(path("child"))'\" &\nprintf 'a=1\\n---\\n'\nwait\n")
        let process = ScriptProcess(url: spot.url)
        var frames = process.start().makeAsyncIterator()
        _ = try await frames.next()
        let child = try await pid("child-pid")

        process.stop()
        try await wait("the end of the child") { !self.runs(child) }

        XCTAssertFalse(exists("child"))
    }

    func testAStopGivesTheScriptTheTerminateSignalAndTimeToEnd() async throws {
        let spot = try writeSpot("term.sh", "#!/bin/sh\ntrap 'sleep 0.1; touch \"\(path("cleaned"))\"; exit 0' TERM\nprintf 'a=1\\n---\\n'\n\(String.longLoop)\n")
        let process = ScriptProcess(url: spot.url)
        var frames = process.start().makeAsyncIterator()
        _ = try await frames.next()

        process.stop()

        try await wait("the clean-up and the end") { self.exists("cleaned") && !process.isRunning }
    }

    func testAScriptThatIgnoresTheTerminateSignalEndsAfterTwoSeconds() async throws {
        let spot = try writeSpot("deaf.sh", "#!/bin/sh\n\(marksTerm("script-term"))\nprintf 'a=1\\n---\\n'\n\(String.longLoop)\n")
        let clock = FakeClock()
        let process = ScriptProcess(url: spot.url, stopClock: clock.value)
        var frames = process.start().makeAsyncIterator()
        _ = try await frames.next()

        process.stop()

        try await wait("the terminate signal in the script") { self.exists("script-term") }
        XCTAssertTrue(process.isRunning)
        XCTAssertTrue(clock.hasTimer(dueIn: 2))
        clock.advance(by: 2)
        try await wait("the end of the process") { !process.isRunning }
    }

    private func writesPid(_ name: String) -> String {
        "echo $$ > '\(path(name)).new' && mv '\(path(name)).new' '\(path(name))'"
    }

    private func deafChild() -> String {
        "sh -c \"trap '' TERM; \(writesPid("child").replacingOccurrences(of: "$$", with: "\\$\\$")); exec sleep 30\" >/dev/null 2>&1 &\n"
    }

    private func marksTerm(_ mark: String) -> String {
        "trap 'touch \(path(mark))' TERM"
    }

    private func deafChild(marking mark: String) -> String {
        "sh -c \"\(marksTerm(mark)); \(writesPid("child").replacingOccurrences(of: "$$", with: "\\$\\$")); \(String.longLoop.replacingOccurrences(of: "$", with: "\\$"))\" >/dev/null 2>&1 &\n"
    }

    private func pid(_ name: String) async throws -> Int32 {
        try await wait("the pid in \(name)") { self.exists(name) }
        return try XCTUnwrap(Int32(try String(contentsOfFile: path(name), encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)))
    }

    private func runs(_ pid: Int32) -> Bool {
        kill(pid, 0) == 0
    }

    func testTheEndOfTheLifelineEndsEachGroupItHoldsEvenAChildThatIgnoresTheTerminateSignal() async throws {
        let spot = try writeSpot("long.sh", "#!/bin/sh\n\(writesPid("script"))\n\(deafChild())printf 'a=1\\n---\\n'\n\(String.longLoop)\n")
        let process = ScriptProcess(url: spot.url, stopPause: 30)
        var frames = process.start().makeAsyncIterator()
        _ = try await frames.next()
        let script = try await pid("script")
        let child = try await pid("child")
        let lifeline = Lifeline(stopPause: Self.stopPause)
        lifeline.enter(script)

        lifeline.end()

        try await wait("the end of the script and its child") { !self.runs(script) && !self.runs(child) }
    }

    func testAGroupThatTheLifelineKeepsEndsAtItsEnd() async throws {
        let spot = try writeSpot("kept.sh", "#!/bin/sh\n\(writesPid("script"))\nprintf 'a=1\\n---\\n'\n\(String.longLoop)\n")
        let process = ScriptProcess(url: spot.url, stopPause: 30)
        var frames = process.start().makeAsyncIterator()
        _ = try await frames.next()
        let script = try await pid("script")
        let lifeline = Lifeline(stopPause: Self.stopPause)
        lifeline.keep(script)

        lifeline.end()

        try await wait("the end of the kept group") { !self.runs(script) }
    }

    func testAScriptAndAChildThatIgnoreTheTerminateSignalAreGoneOnePauseAfterAStop() async throws {
        let spot = try writeSpot("deaf.sh", "#!/bin/sh\n\(marksTerm("script-term"))\n\(writesPid("script"))\n\(deafChild(marking: "child-term"))printf 'a=1\\n---\\n'\n\(String.longLoop)\n")
        let clock = FakeClock()
        let process = ScriptProcess(url: spot.url, stopPause: Self.stopPause, stopClock: clock.value)
        var frames = process.start().makeAsyncIterator()
        _ = try await frames.next()
        let script = try await pid("script")
        let child = try await pid("child")

        process.stop()

        try await wait("the terminate signal in the script and its child") { self.exists("script-term") && self.exists("child-term") }
        XCTAssertTrue(runs(script) && runs(child))
        XCTAssertTrue(clock.hasTimer(dueIn: Self.stopPause))
        clock.advance(by: Self.stopPause)
        try await wait("the end of the script and its child") { !self.runs(script) && !self.runs(child) }
    }

    func testAChildThatIgnoresTheTerminateSignalIsGoneAfterItsScriptEndedAtTheStop() async throws {
        let spot = try writeSpot("parent.sh", "#!/bin/sh\n\(deafChild())printf 'a=1\\n---\\n'\nsleep 30\n")
        let clock = FakeClock()
        let process = ScriptProcess(url: spot.url, stopPause: Self.stopPause, stopClock: clock.value)
        var frames = process.start().makeAsyncIterator()
        _ = try await frames.next()
        let child = try await pid("child")

        process.stop()
        try await wait("the end of the script") { !process.isRunning }

        XCTAssertTrue(runs(child))
        clock.advance(by: Self.stopPause)
        try await wait("the end of the child") { !self.runs(child) }
    }

    func testTheLateKillOfAStoppedScriptIsCancelledWhenItsGroupIsReaped() async throws {
        let spot = try writeSpot("plain.sh", "#!/bin/sh\nprintf 'a=1\\n---\\n'\nexec sleep 30\n")
        let process = ScriptProcess(url: spot.url, stopPause: 30)
        var frames = process.start().makeAsyncIterator()
        _ = try await frames.next()

        process.stop()

        try await wait("the reaped process with no late kill") { !process.isRunning && !process.needsFinish }
    }

    func testAStopLeavesAChildAloneAfterItsCallEndedByItself() async throws {
        let spot = try writeSpot("away.sh", "#!/bin/sh\n\(deafChild())\n")
        let clock = FakeClock()
        let process = ScriptProcess(url: spot.url, stopPause: Self.stopPause, stopClock: clock.value)
        for try await _ in process.start() {}
        let child = try await pid("child")
        defer { kill(child, SIGKILL) }

        process.stop()
        XCTAssertFalse(clock.hasTimer(dueIn: Self.stopPause))
        clock.advance(by: Self.stopPause)

        XCTAssertTrue(process.needsFinish)
        XCTAssertTrue(runs(child))
    }

    func testAnEndOnlyClosesTheInputSoAStayingScriptThatIgnoresItRunsOnAsAJobUntilItIsStopped() async throws {
        let spot = try writeSpot("stay.sh", "#!/bin/sh\n\(marksTerm("script-term"))\n\(writesPid("script"))\nprintf 'a=1\\n---\\n'\n\(String.longLoop)\n")
        let clock = FakeClock()
        let live = ScriptProcess(url: spot.url, mode: .stays, stopPause: Self.stopPause, stopClock: clock.value)
        let job = Flag()
        live.onJob { job.set() }
        var frames = live.start().makeAsyncIterator()
        _ = try await frames.next()
        let script = try await pid("script")

        live.end()
        clock.advance(by: Self.stopPause * 2)
        XCTAssertTrue(job.isSet)
        XCTAssertTrue(live.holdsJob)
        XCTAssertFalse(live.isStopped)
        XCTAssertFalse(exists("script-term"))
        XCTAssertTrue(runs(script))
        live.endJob()
        try await wait("the terminate signal in the script") { self.exists("script-term") }
        clock.advance(by: Self.stopPause)

        try await wait("the end of the script") { !self.runs(script) }
    }

    func testAnEndLetsAStayingScriptFinishItsWorkWithItsInput() async throws {
        let spot = try writeSpot("stay.sh", "#!/bin/sh\nprintf 'a=1\\n---\\n'\ncat >/dev/null\ntouch '\(folder.appendingPathComponent("finished").path)'\n")
        let live = ScriptProcess(url: spot.url, mode: .stays, stopPause: Self.stopPause, stopClock: FakeClock().value)
        var frames = live.start().makeAsyncIterator()
        _ = try await frames.next()

        live.end()

        try await wait("the end of the script with its input") { !live.isLive && !live.needsFinish }
        XCTAssertTrue(exists("finished"))
        XCTAssertFalse(live.isStopped)
    }

    func testAnAnswerEndsWhenItsScriptExitsWhileAChildHoldsItsOutput() async throws {
        let spot = try writeSpot("child.sh", "#!/bin/sh\nsh -c \"\(writesPid("child").replacingOccurrences(of: "$$", with: "\\$\\$")); exec sleep 30\" &\nprintf 'a=1\\n'\nexit 0\n")

        let output = try await ScriptProcess.output(url: spot.url, limit: 60)

        let child = try await pid("child")
        defer { kill(child, SIGKILL) }
        XCTAssertEqual(output, "a=1\n")
        XCTAssertTrue(runs(child))
    }

    func testTheGroupOfARunEndsWithItsLastProcessNotWithItsScript() async throws {
        let spot = try writeSpot("job.sh", "#!/bin/sh\n\(deafChild())printf 'a=1\\n'\n")
        let process = ScriptProcess(url: spot.url, limit: 60)
        let ended = Flag()
        process.onGroupEnd { ended.set() }

        for try await _ in process.start() {}
        let child = try await pid("child")

        XCTAssertFalse(ended.isSet)
        XCTAssertTrue(process.needsFinish)
        kill(child, SIGKILL)
        try await wait("the end of the group") { ended.isSet && !process.needsFinish }
    }

    func testEachFrameOfARunThatCountsSilenceStartsItsLimitAgain() async throws {
        let release = path("release")
        let gate = "while [ ! -f '\(release)' ]; do sleep 0.02; done"
        let spot = try writeSpot("slow.sh", "#!/bin/sh\nprintf 'a=1\\n---\\n'\n\(gate)\nprintf 'b=1\\n---\\n'\nexec sleep 30\n")
        let clock = FakeClock()
        let process = ScriptProcess(url: spot.url, limit: 1, stopPause: Self.stopPause, clock: clock.value)
        process.limitsSilence = true
        var frames = process.start().makeAsyncIterator()
        _ = try await frames.next()

        clock.advance(by: 0.6)
        FileManager.default.createFile(atPath: release, contents: Data())
        _ = try await frames.next()
        clock.advance(by: 0.6)

        XCTAssertFalse(process.isStopped)
        clock.advance(by: 0.5)
        do {
            while try await frames.next() != nil {}
            XCTFail("expected a timeout")
        } catch {
            XCTAssertEqual(error as? SpotError, .timedOut)
        }
    }

    func testACallEndsWhenItsOutputCloses() async throws {
        let pid = folder.appendingPathComponent("away.pid")
        let spot = try writeSpot("away.sh", "#!/bin/sh\nsleep 600 >/dev/null 2>&1 &\necho $! > '\(pid.path)'\nprintf 'a=1\\n'\nexit 0\n")

        let output = try await ScriptProcess.output(url: spot.url, limit: 60)

        let child = try XCTUnwrap(pid_t(String(contentsOf: pid, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)))
        XCTAssertEqual(output, "a=1\n")
        XCTAssertEqual(kill(child, 0), 0, "the call ended while the child that left its output still runs")
        kill(child, SIGKILL)
    }

    func testAFailureNamesItsCodeAndTheLastLineOfItsStderr() async throws {
        let cases: [(name: String, body: String, error: SpotError)] = [
            ("a long stderr", "i=0\nwhile [ $i -lt 5000 ]; do echo \"line $i of the log\" >&2; i=$((i+1)); done\nprintf 'the last\\n\\n' >&2\nprintf 'cut' >&2\nprintf ' short\\n' >&2\nexit 3\n", .failed(3, "cut short")),
            ("many blank lines", "echo boom >&2\ni=0\nwhile [ $i -lt 80000 ]; do echo >&2; i=$((i+1)); done\nexit 3\n", .failed(3, "boom")),
            ("Windows line ends", "printf 'first\\r\\nboom\\r\\n\\r\\n' >&2\nexit 3\n", .failed(3, "boom")),
            ("a kill by something else", "kill -KILL $$\n", .failed(9, ""))
        ]

        for (index, test) in cases.enumerated() {
            let spot = try writeSpot("fails\(index).sh", "#!/bin/sh\n\(test.body)")

            do {
                _ = try await ScriptProcess.output(url: spot.url, limit: 60)
                XCTFail("expected a failure: \(test.name)")
            } catch {
                XCTAssertEqual(error as? SpotError, test.error, test.name)
            }
        }
    }

    func testAOutOfTimeFirstFrameStopsTheScript() async throws {
        let spot = try writeSpot("late.sh", "#!/bin/sh\n\(writesPid("script"))\nsleep 30\ntouch '\(path("went-on"))'\n")

        do {
            _ = try await ScriptProcess.output(url: spot.url, limit: 1)
            XCTFail("expected a timeout")
        } catch SpotError.timedOut {
        }
        let script = try await pid("script")
        try await wait("the end of the script") { !self.runs(script) }

        XCTAssertFalse(exists("went-on"))
    }
}

private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    var isSet: Bool {
        lock.withLock { value }
    }

    func set() {
        lock.withLock { value = true }
    }
}
