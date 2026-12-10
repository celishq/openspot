import XCTest
@testable import OpenspotCore

final class RecordingStreamTests: XCTestCase {
    private final class StreamScreen: MacScreen, @unchecked Sendable {
        private let lock = NSLock()
        private var held: FileHandle?
        private var starts: [ScreenCapture] = []

        var started: [ScreenCapture] { lock.withLock { starts } }
        var isHeld: Bool { lock.withLock { held != nil } }

        func devices() async -> [ScreenDevice] { [] }
        func shot(_ capture: ScreenCapture, in folder: URL) async throws -> URL? { nil }
        func picture(of capture: ScreenCapture) async throws -> ScreenPicture? { nil }

        func startRecording(_ capture: ScreenCapture, in folder: URL, stream: FileHandle?) async throws {
            lock.withLock {
                starts.append(capture)
                held = stream
            }
        }

        func send(_ text: String) {
            lock.withLock { held?.write(Data(text.utf8)) }
        }

        func stopRecording() async throws -> ScreenRecording {
            lock.withLock { held = nil }
            return ScreenRecording(file: ScreenRecording.stream, events: "/e.jsonl", seconds: 2)
        }

        func recording() async throws -> ScreenRecording? {
            ScreenRecording(file: ScreenRecording.stream, seconds: 2)
        }
    }

    private var folder: URL!
    private var socket: CommandSocket?
    private let screen = StreamScreen()

    override func setUpWithError() throws {
        folder = try temporaryFolder(named: "rs-\(UUID().uuidString.prefix(8))")
        socket = CommandSocket(folder: folder, api: CommandAPI(mac: Mac(screen: screen), places: .test(["OPENSPOT_CONFIG": folder.path])))
    }

    override func tearDownWithError() throws {
        socket?.close()
    }

    private func connect() -> SocketConnection {
        SocketConnection(path: folder.appendingPathComponent(CommandSocket.name).path)
    }

    private func request(_ argv: [String]) -> [String: Any] {
        ["jsonrpc": "2.0", "id": 1, "method": "ask", "params": ["argv": argv, "cwd": folder.path]]
    }

    private func ask(_ argv: [String]) throws -> SocketConnection.Exchange {
        let connection = connect()
        defer { connection.close() }
        try connection.send(request(argv))
        return try connection.exchange()
    }

    private func alone(_ argv: [String], isTerminal: Bool) async -> CommandAnswer {
        let api = CommandAPI(mac: Mac(screen: screen), places: .test(["OPENSPOT_CONFIG": folder.path]))
        let output = CommandOutput(isTerminal: isTerminal) { _, _ in }
        return await api.work(for: .test(argv), input: { "" }, output: output)?() ?? CommandAnswer()
    }

    func testAStreamedRecordingReturnsAtOnceAndItsHolderWritesToTheReaderUntilTheStop() async throws {
        let connection = connect()
        defer { connection.close() }
        try connection.send(request(["screen", "record", "start", "area:0,0,10,10", "mic", "-"]))

        let reply = try XCTUnwrap(try connection.next())
        XCTAssertEqual((reply["result"] as? [String: Any])?["code"] as? Int, 0)
        XCTAssertEqual(screen.started.map(\.file), ["-"])
        screen.send("moof")
        try await wait("the bytes the holder wrote after the call") {
            connection.take(4)
            return connection.printed == Data("moof".utf8)
        }
        XCTAssertFalse(connection.hasEnded())

        let stop = try ask(["screen", "record", "stop"])

        XCTAssertEqual(stop.code, 0)
        XCTAssertEqual(stop.stdout, "/e.jsonl\n")
        try await wait("the end of the stream") { connection.hasEnded() }
    }

    func testTheCameraInAStreamIsRefusedWithALineThatNamesIt() throws {
        let answer = try ask(["screen", "record", "start", "area:0,0,10,10", "camera", "-"])

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.stderr, "Openspot cannot stream the camera. Name a .mp4 or .mov file to record it beside the video.\n")
        XCTAssertTrue(screen.started.isEmpty)
    }

    func testAStreamToATerminalIsRefused() async {
        let answer = await alone(["screen", "record", "start", "area:0,0,10,10", "-"], isTerminal: true)

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "Openspot cannot write a video to the terminal. Name a file, or pipe it to a command.\n")
        XCTAssertTrue(screen.started.isEmpty)
    }

    func testAStreamWithNoStdoutOfTheCommandIsRefused() async {
        let answer = await alone(["screen", "record", "start", "area:0,0,10,10", "-"], isTerminal: false)

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "Openspot can stream a video only to the stdout of the `openspot` command. Name a file.\n")
        XCTAssertTrue(screen.started.isEmpty)
    }

    func testTheStatusOfAStreamSaysStreamInPlaceOfItsFile() throws {
        let status = try ask(["screen", "record", "status"])
        let streamed = ScreenRecording(file: ScreenRecording.stream, events: "/e.jsonl", seconds: 3, state: .ended)

        XCTAssertEqual(status.stdout, "state=recording\nstream=stdout\nseconds=2\n")
        XCTAssertEqual(ScreenRecording(block: streamed.block), streamed)
    }
}
