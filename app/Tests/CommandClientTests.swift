import XCTest
@testable import OpenspotCore

final class CommandClientTests: XCTestCase {
    private var testClient: TestClient!
    private var socket: CommandSocket?

    private var folder: URL { testClient.folder }
    private var config: URL { testClient.config }
    private var handed: String { "--config \(config.path) " }
    private var client: URL { testClient.program }

    override func setUpWithError() throws {
        testClient = try TestClient()
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("A.app/Contents/MacOS"), withIntermediateDirectories: true)
        try "#!/bin/sh\necho \"app: $*\"\n".writeScript(to: folder.appendingPathComponent("A.app/Contents/MacOS/Openspot"))
    }

    override func tearDownWithError() throws {
        socket?.close()
        testClient.remove()
    }

    private func listen() {
        socket = CommandSocket(folder: config, api: CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": config.path]), nouns: CommandNoun.all + [EchoCall.noun]))
    }

    private func run(_ program: URL, _ arguments: [String], input: String = "", variables: [String: String] = [:]) throws -> (output: String, errors: String, code: Int32) {
        let process = Process()
        let output = Pipe()
        let errors = Pipe()
        let stdin = Pipe()
        process.executableURL = program
        process.arguments = arguments
        process.environment = ["OPENSPOT_CONFIG": config.path, "PATH": "/usr/bin:/bin"].merging(variables) { _, new in new }
        process.standardOutput = output
        process.standardError = errors
        process.standardInput = stdin
        try process.run()
        stdin.fileHandleForWriting.write(Data(input.utf8))
        try stdin.fileHandleForWriting.close()
        let printed = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let said = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (printed, said, process.terminationStatus)
    }

    func testNoVariableNamesTheSpotOfACaller() async throws {
        let runs = await SpotRuns()
        socket = CommandSocket(folder: config, api: CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": config.path]), runs: runs))
        _ = runs.callers.issue(for: Spot(id: "home/coffee", name: "Coffee", url: folder.appendingPathComponent("coffee.sh")))

        let claimed = try run(client, ["setting", "set", "tone", "cold"], variables: ["OPENSPOT_ID": "home/tea", "OPENSPOT_TOKEN": "0123456789abcdef0123456789abcdef"])

        XCTAssertNotEqual(claimed.code, 0)
        let kept = ConfigFile(url: config.appendingPathComponent("config.toml")).read()
        XCTAssertNil(kept.setting("tone", of: "home/coffee"))
        XCTAssertNil(kept.setting("tone", of: "home/tea"))
    }

    func testAPersonInTerminalAndACopiedTokenOfABuiltInReachNoKey() async throws {
        let runs = await SpotRuns()
        let app = FakeRunningApp()
        socket = CommandSocket(folder: config, api: CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": config.path]), app: app, runs: runs))
        let account = Spot(id: "openspot/account", name: "Account", url: folder.appendingPathComponent("account.sh"), uses: [.account]).builtIn()
        _ = runs.callers.issue(for: account)
        let copied = ["OPENSPOT_TOKEN": "0123456789abcdef0123456789abcdef"]
        let refused = "Only Openspot's own spots can reach your account key.\n"

        for arguments in [["account", "new", "tony"], ["account", "sign-out"], ["account", "sync", "off"]] {
            XCTAssertEqual(try run(client, arguments).errors, refused, "\(arguments)")
            XCTAssertEqual(try run(client, arguments, variables: copied).errors, refused, "\(arguments)")
        }

        let opened = await app.opened
        XCTAssertEqual(opened, [])
        XCTAssertNil(try AccountStore.standard(environment: ["OPENSPOT_CONFIG": config.path], home: folder, devState: nil).key())
    }

    func testACommandInsideAnAppReachesItsOwnAppWhateverItsConfigVariableNames() throws {
        let own = folder.appendingPathComponent("own", isDirectory: true)
        try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
        try "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<plist version=\"1.0\"><dict><key>OpenspotDevState</key><string>\(own.path)</string></dict></plist>\n"
            .write(to: folder.appendingPathComponent("A.app/Contents/Info.plist"), atomically: true, encoding: .utf8)
        listen()
        let ownSocket = CommandSocket(folder: own, api: CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": own.path])))
        defer { ownSocket?.close() }

        let answer = try run(client, ["setting", "set", "--spot", "home/tea", "tone", "warm"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(ConfigFile(url: own.appendingPathComponent("config.toml")).read().setting("tone", of: "home/tea"), "warm")
        XCTAssertNil(ConfigFile(url: config.appendingPathComponent("config.toml")).read().setting("tone", of: "home/tea"))
    }

    func testAQuitWithNoConfigEndsTheAppOfItsBuildThatARenderOnAnotherFolderStarted() async throws {
        let own = folder.appendingPathComponent("own", isDirectory: true)
        try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
        try "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<plist version=\"1.0\"><dict><key>OpenspotDevState</key><string>\(own.path)</string></dict></plist>\n"
            .write(to: folder.appendingPathComponent("A.app/Contents/Info.plist"), atomically: true, encoding: .utf8)
        let app = FakeRunningApp()
        let ownSocket = CommandSocket(folder: own, api: CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": own.path]), app: app))
        defer { ownSocket?.close() }

        _ = try run(client, ["--config", config.path, "app", "quit"])
        let missed = await app.quits
        let quit = try run(client, ["app", "quit"], variables: ["OPENSPOT_CONFIG": ""])

        XCTAssertEqual(missed, 0)
        XCTAssertEqual(quit.code, 0, quit.errors)
        let quits = await app.quits
        XCTAssertEqual(quits, 1)
    }

    func testTheRunningAppAnswersACall() throws {
        listen()

        let answer = try run(client, ["version"])

        XCTAssertEqual(answer.output, (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown") + "\n")
        XCTAssertEqual(answer.code, 0)
    }

    func testStdinStderrAndTheCodeComeThroughTheSocket() throws {
        listen()

        XCTAssertEqual(try run(client, ["check", "sheet"], input: "frame=\ntitle=Hi\n").output, "the sheet has no parts\n1 faults.\n")
        XCTAssertEqual(try run(client, ["check", "sheet"], input: "frame=\ntitle=Hi\n").code, 1)
        let unknown = try run(client, ["calc", "2+2"])
        XCTAssertTrue(unknown.errors.hasPrefix("openspot cannot do this: calc 2+2\n"))
        XCTAssertEqual(unknown.code, 2)
    }

    func testEveryByteGoesThroughTheCommandBothWaysUnchanged() throws {
        listen()
        let bytes = Data((0..<(256 * 1024)).map { UInt8($0 % 256) })
        let process = Process()
        let output = Pipe()
        let stdin = Pipe()
        process.executableURL = client
        process.arguments = ["echo", "bytes"]
        process.environment = ["OPENSPOT_CONFIG": config.path, "PATH": "/usr/bin:/bin"]
        process.standardOutput = output
        process.standardInput = stdin
        try process.run()
        let writer = stdin.fileHandleForWriting
        DispatchQueue.global().async {
            writer.write(bytes)
            try? writer.close()
        }
        let printed = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        XCTAssertEqual(process.terminationStatus, 0)
        XCTAssertEqual(printed, bytes)
    }

    func testACallKnowsWhetherItsStdoutIsATerminal() throws {
        listen()
        var main: Int32 = -1
        var side: Int32 = -1
        XCTAssertEqual(openpty(&main, &side, nil, nil, nil), 0)
        let terminal = FileHandle(fileDescriptor: main, closeOnDealloc: true)
        let process = Process()
        process.executableURL = client
        process.arguments = ["echo", "terminal"]
        process.environment = ["OPENSPOT_CONFIG": config.path, "PATH": "/usr/bin:/bin"]
        process.standardOutput = FileHandle(fileDescriptor: side, closeOnDealloc: true)
        process.standardInput = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        let shown = String(decoding: terminal.availableData, as: UTF8.self)

        XCTAssertEqual(process.terminationStatus, 0)
        XCTAssertTrue(shown.hasPrefix("terminal"), shown)
        XCTAssertEqual(try run(client, ["echo", "terminal"]).output, "pipe\n")
    }

    func testACallThatTakesNoStdinLeavesItForTheNextReader() throws {
        listen()
        let file = folder.appendingPathComponent("calls")
        try "call=next\n".write(to: file, atomically: true, encoding: .utf8)
        let stdin = try FileHandle(forReadingFrom: file)
        defer { try? stdin.close() }
        let process = Process()
        process.executableURL = client
        process.arguments = ["version"]
        process.environment = ["OPENSPOT_CONFIG": config.path, "PATH": "/usr/bin:/bin"]
        process.standardOutput = FileHandle.nullDevice
        process.standardInput = stdin
        try process.run()
        process.waitUntilExit()

        XCTAssertEqual(process.terminationStatus, 0)
        XCTAssertEqual(try stdin.offset(), 0)
    }

    func testAPipedStdinThatComesInPartsReachesTheCall() throws {
        listen()
        let process = Process()
        let output = Pipe()
        let stdin = Pipe()
        process.executableURL = client
        process.arguments = ["check", "sheet"]
        process.environment = ["OPENSPOT_CONFIG": config.path, "PATH": "/usr/bin:/bin"]
        process.standardOutput = output
        process.standardInput = stdin
        try process.run()
        stdin.fileHandleForWriting.write(Data("frame=\ntitle=Hi\n".utf8))
        stdin.fileHandleForWriting.write(Data("text=Привіт\n".utf8))
        try stdin.fileHandleForWriting.close()
        let printed = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()

        XCTAssertEqual(printed, "the sheet has no parts\nthe root has an unknown key: text\n2 faults.\n")
    }

    func testWithNoSocketItStartsTheAppWithTheSameArgumentsAndNoWordsAskForHelp() throws {
        XCTAssertEqual(try run(client, ["guide"]).output, "app: \(handed)guide\n")
        XCTAssertEqual(try run(client, []).output, "app: \(handed)help\n")
    }

    func testAConfigGivenToTheCommandIsTheAppItReaches() throws {
        let other = folder.appendingPathComponent("other", isDirectory: true)
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)

        let otherSocket = CommandSocket(folder: other, api: CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": other.path])))
        defer { otherSocket?.close() }
        listen()

        let answer = try run(client, ["--config", other.path, "setting", "set", "--spot", "home/tea", "tone", "warm"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(ConfigFile(url: other.appendingPathComponent("config.toml")).read().setting("tone", of: "home/tea"), "warm")
    }

    func testTheCommandRunsTheProgramThatTheInfoOfItsBundleNames() throws {
        let contents = folder.appendingPathComponent("A.app/Contents")
        try "<plist><dict><key>CFBundleExecutable</key>\n<string>OpenspotNightly</string></dict></plist>".write(to: contents.appendingPathComponent("Info.plist"), atomically: true, encoding: .utf8)
        try "#!/bin/sh\necho \"nightly: $*\"\n".writeScript(to: contents.appendingPathComponent("MacOS/OpenspotNightly"))

        XCTAssertEqual(try run(client, []).output, "nightly: help\n")
    }

    private func start(_ arguments: [String], variables: [String: String] = [:]) throws -> (process: Process, output: Pipe, errors: Pipe) {
        let process = Process()
        let output = Pipe()
        let errors = Pipe()
        process.executableURL = client
        process.arguments = arguments
        process.environment = ["OPENSPOT_CONFIG": config.path, "PATH": "/usr/bin:/bin"].merging(variables) { _, new in new }
        process.standardOutput = output
        process.standardError = errors
        process.standardInput = FileHandle.nullDevice
        try process.run()
        return (process, output, errors)
    }

    private func exists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: folder.appendingPathComponent(name).path)
    }

    func testALiveCallWithNoAppStartsItInTheBackgroundAndAsksItsSocket() async throws {
        try "#!/bin/sh\nif [ $# -gt 2 ]; then echo \"app: $*\"; else touch '\(folder.appendingPathComponent("started").path)'; fi\n".writeScript(to: folder.appendingPathComponent("A.app/Contents/MacOS/Openspot"))
        let run = try start(["app", "status"])

        try await wait("the start of the app") { exists("started") }
        listen()
        try await wait("the end of the call") { !run.process.isRunning }

        let printed = String(decoding: run.output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        XCTAssertTrue(printed.hasPrefix("item=status\nversion="), printed)
        XCTAssertEqual(run.process.terminationStatus, 0)
    }

    func testALiveCallFailsAndSaysSoWhenTheAppDoesNotStartInTime() async throws {
        let run = try start(["spot", "open", "x"], variables: ["OPENSPOT_START_WAIT": "0.3"])

        try await wait("the end of the call") { !run.process.isRunning }

        let said = String(decoding: run.errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        XCTAssertEqual(said, "Openspot did not start within 0.3 seconds, so this call did not run. Open Openspot, then run it again.\n")
        XCTAssertEqual(String(decoding: run.output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self), "")
        XCTAssertEqual(run.process.terminationStatus, 3)
    }

    func testAQuitOrTheStatsOfAClosedAppStartNoApp() async throws {
        for call in [["app", "quit"], ["spot", "stats"]] {
            let run = try start(call, variables: ["OPENSPOT_START_WAIT": "5"])

            try await wait("the end of the call") { !run.process.isRunning }

            XCTAssertEqual(String(decoding: run.output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self), "app: \(handed)\(call.joined(separator: " "))\n")
        }
    }

    func testCtrlCStopsTheWorkOfTheCallInTheAppAndItChangesNothing() async throws {
        socket = CommandSocket(folder: config, api: CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": config.path]), app: SlowApp(folder: folder)))
        let run = try start(["setting", "change", "--spot", "repos", "folder"])
        try await wait("the start of the work") { exists("started") }

        run.process.interrupt()

        try await wait("the end of the work") { exists("ended") }
        try await wait("the end of the command") { !run.process.isRunning }
        XCTAssertFalse(exists("far"))
        XCTAssertEqual(run.process.terminationStatus, 130)
    }

    func testOnlyACallThatNeedsTheStateOfTheAppIsLive() {
        for live in [["app", "status"], ["spot", "open", "x"], ["setting", "change", "k"], ["update", "check"], ["batch"]] {
            XCTAssertTrue(CommandKind.needsApp(live), live.joined(separator: " "))
        }
        for files in [["spot", "list"], ["setting", "get", "k"], ["version"], ["setting", "set", "--spot", "openspot", "login", "true"], ["app", "quit"], ["spot", "stats"], ["guide"], ["screen", "shot"], [], ["spot", "open", "--help"], ["app", "status", "-h"]] {
            XCTAssertFalse(CommandKind.needsApp(files), files.joined(separator: " "))
        }
    }

    func testTheHelpFlagsOfTheClientAreThoseOfTheHelpNoun() {
        XCTAssertEqual(CommandKind.help, Set(HelpCall.noun.flags))
    }

    func testTheListsOfTheClientAreTheFlagsOfTheVerbTable() {
        var live: Set<String> = []
        var pure: Set<String> = []
        for noun in CommandNoun.all {
            for verb in noun.verbs {
                let words = [noun.name] + verb.words
                if verb.rule.flags.contains(.needsApp) { live.insert(words.joined(separator: " ")) }
                if verb.rule.flags.contains(.pure) { pure.insert(words.joined(separator: " ")) }
                XCTAssertEqual(CommandKind.needsApp(words + ["x"]), verb.rule.flags.contains(.needsApp), words.joined(separator: " "))
                XCTAssertEqual(CommandKind.isPure(words + ["x"]), verb.rule.flags.contains(.pure), words.joined(separator: " "))
            }
        }

        XCTAssertEqual(CommandKind.live, live)
        XCTAssertEqual(CommandKind.pure, pure)
    }

    func testAPureCallOrOneThatRunsAloneOpensNoSocketAndStartsTheApp() throws {
        listen()

        for call in [["emoji", "list", "--tone", "dark"], ["symbols", "list"], ["render", "sheet", "x.png"]] {
            XCTAssertEqual(try run(client, call).output, "app: \(handed)\(call.joined(separator: " "))\n")
        }
    }

    func testThroughALinkItStartsTheAppOfItsResolvedPath() throws {
        let link = folder.appendingPathComponent("openspot")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: client)

        XCTAssertEqual(try run(link, ["spot", "new", "x"]).output, "app: \(handed)spot new x\n")
    }
}
