import XCTest
import os
@testable import OpenspotCore

final class CommandSocketTests: XCTestCase {
    private var folder: URL!
    private var socket: CommandSocket?
    private var clock: CommandSocket?

    override func setUpWithError() throws {
        folder = try temporaryFolder(named: "os-\(UUID().uuidString.prefix(8))")
        socket = CommandSocket(folder: folder, api: CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.path, "OPENSPOT_SPOTS": folder.appendingPathComponent("spots").path])))
    }

    override func tearDownWithError() throws {
        socket?.close()
        clock?.close()
    }

    private func connect() -> SocketConnection {
        SocketConnection(path: folder.appendingPathComponent(CommandSocket.name).path)
    }

    private func request(_ argv: [String], env: [String: String]? = nil, cwd: String? = nil) -> [String: Any] {
        ["jsonrpc": "2.0", "id": 7, "method": "ask", "params": ["argv": argv, "cwd": cwd ?? folder.path].merging(env.map { ["env": $0] } ?? [:]) { _, new in new }]
    }

    private func ask(_ argv: [String], env: [String: String]? = nil, cwd: String? = nil, input: [String] = []) throws -> SocketConnection.Exchange {
        let connection = connect()
        defer { connection.close() }
        try connection.send(request(argv, env: env, cwd: cwd), input: input.isEmpty ? nil : input)
        return try connection.exchange()
    }

    private func exists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: folder.appendingPathComponent(name).path)
    }

    func testOnlyThePersonCanReachTheSocket() throws {
        let mode = try XCTUnwrap(FileManager.default.attributesOfItem(atPath: folder.appendingPathComponent(CommandSocket.name).path)[.posixPermissions] as? Int)

        XCTAssertEqual(mode & 0o777, 0o600)
    }

    private var version: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown") + "\n"
    }

    func testACallStreamsItsOutputOrItsStderrThenItsCode() throws {
        let answer = try ask(["version"])

        XCTAssertEqual(answer.reply["id"] as? Int, 7)
        XCTAssertEqual(answer.stdout, version)
        XCTAssertEqual(answer.stderr, "")
        XCTAssertEqual(answer.code, 0)

        let failed = try ask(["calc", "2+2"])
        XCTAssertTrue(failed.stderr.hasPrefix("openspot cannot do this: calc 2+2"))
        XCTAssertEqual(failed.code, 2)
    }

    func testACallThatRunsAloneGetsAnError() throws {
        let answer = try ask(["render", "sheet", "x.png"])

        XCTAssertNil(answer.reply["result"])
        XCTAssertEqual((answer.reply["error"] as? [String: Any])?["code"] as? Int, -32000)
    }

    func testTheCallReadsTheStdinItWasHanded() throws {
        let answer = try ask(["check", "sheet"], input: ["frame=\ntitle=", "Hi\n"])

        XCTAssertEqual(answer.stdout, "the sheet has no parts\n1 faults.\n")
        XCTAssertEqual(answer.code, 1)
    }

    func testASlowCallSendsItsFirstChunkBeforeItsEnd() async throws {
        socket?.close()
        socket = CommandSocket(folder: folder, api: CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.path]), app: SlowApp(folder: folder)))
        let connection = connect()
        defer { connection.close() }
        try connection.send(request(["batch"]), input: ["version\nsetting change --spot repos folder\n"])

        connection.take(4096)

        XCTAssertTrue(String(decoding: connection.printed, as: UTF8.self).hasPrefix(version))
        XCTAssertFalse(exists("ended"))
    }

    func testAClosedConnectionStopsItsCallAndTheCallChangesNothing() async throws {
        socket?.close()
        socket = CommandSocket(folder: folder, api: CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.path]), app: SlowApp(folder: folder)))
        let connection = connect()
        try connection.send(request(["setting", "change", "--spot", "repos", "folder"]))
        try await wait("the start of the work") { exists("started") }

        connection.close()

        try await wait("the end of the work") { exists("ended") }
        XCTAssertFalse(exists("far"))
    }

    func testTheConfigAndTheSpotsOfACallerChangeNothingTheAppWrites() throws {
        let other = folder.appendingPathComponent("other")
        let env = ["OPENSPOT_CONFIG": other.appendingPathComponent("config").path, "OPENSPOT_SPOTS": other.appendingPathComponent("spots").path, "OPENSPOT_ID": "home/coffee"]

        _ = try ask(["setting", "set", "--spot", "notes", "tone", "warm"], env: env)
        _ = try ask(["setting", "set", "tone", "warm"], env: env)
        _ = try ask(["spot", "new", "Tea"], env: env)

        XCTAssertFalse(FileManager.default.fileExists(atPath: other.path))
        let config = ConfigFile(url: folder.appendingPathComponent("config.toml")).read()
        XCTAssertEqual(config.setting("tone", of: "notes"), "warm")
        XCTAssertNil(config.setting("tone", of: "home/coffee"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("spots/tea.spot").path))
    }

    func testARelativeSourceOfSpotAddIsReadFromTheWorkingFolderOfTheCaller() throws {
        let source = folder.appendingPathComponent("sources/tea")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        try "#!/bin/sh\n".writeScript(to: source.appendingPathComponent("tea.sh"))
        let spots = folder.appendingPathComponent("spots").path

        let answer = try ask(["spot", "add", "tea"], cwd: folder.appendingPathComponent("sources").path)

        XCTAssertEqual(answer.code, 0, answer.stderr)
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots + "/tea.spot/tea.sh"))
    }

    func testALineThatIsNoRequestGetsAnError() throws {
        let connection = connect()
        defer { connection.close() }
        connection.send(line: "hello")

        XCTAssertEqual((try connection.exchange().reply["error"] as? [String: Any])?["code"] as? Int, -32700)
    }

    private func listen(_ limits: CommandConnection.Limits = CommandConnection.Limits(), mac: Mac = Mac(), peer: @escaping @Sendable (Int32) -> pid_t? = CommandSocket.peer(of:)) {
        socket?.close()
        socket = CommandSocket(folder: folder, api: CommandAPI(mac: mac, places: .test(["OPENSPOT_CONFIG": folder.path])), limits: limits, peer: peer)
    }

    private func isClosed(_ connection: SocketConnection) -> Bool {
        var watched = pollfd(fd: connection.descriptor, events: Int16(POLLIN), revents: 0)
        return poll(&watched, 1, 0) > 0 && watched.revents & Int16(POLLHUP) != 0
    }

    private func tick() async throws {
        let silent = SocketConnection(path: folder.appendingPathComponent("clock").appendingPathComponent(CommandSocket.name).path)
        defer { silent.close() }
        try await wait("the close of a silent caller of the clock") { isClosed(silent) }
    }

    private func askForMuch(_ connection: SocketConnection) throws {
        try connection.send(request(["batch"]), input: [String(repeating: "help --json\n", count: 200)])
    }

    private func hasAReply(_ connection: SocketConnection) throws -> Bool {
        while let line = try connection.next() {
            if line["result"] != nil || line["error"] != nil { return true }
        }
        return false
    }

    func testASilentCallerHoldsNoThread() async throws {
        listen(CommandConnection.Limits(caller: 600))
        let path = folder.appendingPathComponent(CommandSocket.name).path
        var silent: [SocketConnection] = []
        defer { silent.forEach { $0.close() } }
        for _ in 0..<80 {
            try await wait("the connection of a silent caller") {
                let caller = SocketConnection(path: path, mustConnect: false)
                if caller.isConnected { silent.append(caller) } else { caller.close() }
                return caller.isConnected
            }
        }

        let answer = try ask(["version"])

        XCTAssertEqual(answer.code, 0)
    }

    func testACallerThatStaysSilentGetsAnErrorAndIsClosed() async throws {
        listen(CommandConnection.Limits(caller: 0.05))
        let connection = connect()
        defer { connection.close() }

        try await wait("the close of the silent caller") { isClosed(connection) }

        XCTAssertEqual((try connection.next()?["error"] as? [String: Any])?["code"] as? Int, -32700)
        XCTAssertNil(try connection.next())
    }

    func testARequestLineOverTheLimitIsClosed() async throws {
        listen(CommandConnection.Limits(caller: 600, line: 1024))
        let connection = connect()
        defer { connection.close() }
        let bytes = [UInt8](repeating: UInt8(ascii: "a"), count: 4096)
        XCTAssertEqual(write(connection.descriptor, bytes, bytes.count), bytes.count)

        try await wait("the close of the long line") { isClosed(connection) }

        XCTAssertNil(try connection.next())
    }

    func testAReaderThatTakesNoByteInTimeIsClosedWithNoReply() async throws {
        listen(CommandConnection.Limits(reader: 0.05))
        let connection = connect()
        defer { connection.close() }
        try askForMuch(connection)

        try await wait("the close of the stopped reader") { isClosed(connection) }

        XCTAssertFalse(try hasAReply(connection))
    }

    func testAReaderWithMoreOutputWaitingThanTheLimitIsClosedWithNoReply() async throws {
        listen(CommandConnection.Limits(reader: 600, output: 65_536))
        let connection = connect()
        defer { connection.close() }
        try askForMuch(connection)

        try await wait("the close of the reader that is behind") { isClosed(connection) }

        XCTAssertFalse(try hasAReply(connection))
    }

    func testAnAnswerOverTheOutputLimitReachesAReaderThatKeepsUp() throws {
        let text = String(repeating: "0123456789abcdef", count: 65_536)
        listen(CommandConnection.Limits(output: 65_536), mac: Mac(clipboard: FakeClipboard(text: text)))

        let answer = try ask(["clipboard", "read"])

        XCTAssertEqual(answer.code, 0)
        XCTAssertTrue(answer.stdout.trimmingCharacters(in: .newlines) == text)
    }

    func testAReaderThatIsSlowButTakesBytesGetsTheWholeAnswer() async throws {
        listen(CommandConnection.Limits(reader: 1))
        clock = CommandSocket(folder: folder.appendingPathComponent("clock"), api: CommandAPI(mac: Mac(), places: .test()), limits: CommandConnection.Limits(caller: 0.01))
        let slow = connect()
        let stopped = connect()
        defer {
            slow.close()
            stopped.close()
        }
        try askForMuch(slow)
        try askForMuch(stopped)

        var taken = 0
        while !isClosed(stopped) {
            slow.take(4096)
            taken += 4096
            try await tick()
        }
        let answer = try slow.exchange()

        XCTAssertGreaterThan(answer.stdout.utf8.count, taken)
        XCTAssertEqual(answer.code, 0)
        XCTAssertEqual(answer.stdout.components(separatedBy: "\"command\":\"openspot guide\"").count - 1, 200)
    }

    func testTheCallerOfEachLineIsReadOnceWhileItsConnectionIsOpen() async throws {
        let reads = OSAllocatedUnfairLock(initialState: [Bool]())
        listen(peer: { descriptor in
            reads.withLock { $0.append(fcntl(descriptor, F_GETFD) >= 0) }
            return getpid()
        })

        for _ in 0..<20 {
            let connection = connect()
            try connection.send(request(["version"]))
            connection.close()
        }

        try await wait("the read of each caller") { reads.withLock { $0.count } >= 20 }
        XCTAssertEqual(reads.withLock { $0 }, Array(repeating: true, count: 20))
    }

    func testARequestWithNoDescriptorsGetsAnError() throws {
        let connection = connect()
        defer { connection.close() }
        let line = try JSONSerialization.data(withJSONObject: request(["version"]))
        connection.send(line: String(decoding: line, as: UTF8.self))

        XCTAssertEqual((try connection.next()?["error"] as? [String: Any])?["code"] as? Int, -32700)
    }

    func testEveryByteGoesThroughTheSocketBothWaysUnchanged() throws {
        socket?.close()
        socket = CommandSocket(folder: folder, api: CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.path]), nouns: CommandNoun.all + [EchoCall.noun]))
        let bytes = Data((0..<(256 * 1024)).map { UInt8($0 % 256) })
        let connection = connect()
        defer { connection.close() }
        try connection.send(request(["echo", "bytes"]), bytes: bytes)

        let answer = try connection.exchange()

        XCTAssertEqual(answer.code, 0)
        XCTAssertEqual(answer.output, bytes)
    }

    func testAnEndedCallClosesEachDescriptorItWasHanded() async throws {
        let connection = connect()
        defer { connection.close() }
        try connection.send(request(["version"]), holdsInput: true)

        XCTAssertEqual(try connection.exchange().code, 0)
        try await wait("the close of stdout and stderr") { connection.hasEnded() }
        try await wait("the close of stdin") { connection.isInputClosed() }
    }

    func testAnEndedCallLeavesTheFlagsOfItsDescriptorsAsTheyWere() throws {
        let connection = connect()
        defer { connection.close() }
        try connection.send(request(["version"]), keepsOutputEnd: true)

        XCTAssertEqual((try connection.next()?["result"] as? [String: Any])?["code"] as? Int, 0)
        XCTAssertEqual(fcntl(connection.outputEnd, F_GETFL) & O_NONBLOCK, 0)
    }

    func testAStoppedCallClosesEachDescriptorItWasHanded() async throws {
        socket?.close()
        socket = CommandSocket(folder: folder, api: CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.path]), app: SlowApp(folder: folder)))
        let connection = connect()
        defer { connection.close() }
        try connection.send(request(["setting", "change", "--spot", "repos", "folder"]), holdsInput: true)
        try await wait("the start of the work") { exists("started") }

        Darwin.shutdown(connection.descriptor, SHUT_RDWR)

        try await wait("the close of stdout and stderr") { connection.hasEnded() }
        try await wait("the close of stdin") { connection.isInputClosed() }
        try await wait("the end of the work") { exists("ended") }
        XCTAssertFalse(exists("far"))
    }

    func testAReaderThatQuitsEarlyEndsTheCallAsABrokenPipe() throws {
        let connection = connect()
        defer { connection.close() }
        try connection.send(request(["help"]), readsOutput: false)

        XCTAssertEqual(try connection.exchange().code, 141)
        XCTAssertEqual(try ask(["version"]).stdout, version)
    }

    func testARequestWhoseCallerCannotBeReadIsRefused() throws {
        listen(peer: { _ in nil })

        let answer = try ask(["setting", "set", "--spot", "notes", "tone", "warm"])

        XCTAssertEqual((answer.reply["error"] as? [String: Any])?["code"] as? Int, -32001)
        XCTAssertNil(ConfigFile(url: folder.appendingPathComponent("config.toml")).read().setting("tone", of: "notes"))
    }
}
