import XCTest
@testable import OpenspotCore

@MainActor
final class SpotPathTests: XCTestCase {
    private final class Pictures: MacImages, @unchecked Sendable {
        func text(in image: Data) async throws -> [String] { [String(decoding: image, as: UTF8.self)] }
        func codes(in image: Data) async throws -> [ImageCode] { [] }
    }

    private var folder: URL!
    private var home: URL!
    private var outside: URL!
    private var secret: URL!
    private var runs: SpotRuns!

    override func setUp() async throws {
        folder = try temporaryFolder()
        runs = SpotRuns()
        home = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["HOME"], "the test scheme gives a private home"), isDirectory: true).standardizedFileURL
        outside = home.appendingPathComponent("Documents/sp-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        secret = outside.appendingPathComponent("secret.png")
        try Data("secret".utf8).write(to: secret)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: outside)
    }

    private func spot(_ id: String = "list", uses: Set<SpotUse> = [], files: [String] = []) -> Spot {
        Spot(id: id, name: "List", url: folder.appendingPathComponent("\(id).js"), dataName: id, settings: files.isEmpty ? [] : [Manifest.Setting(Manifest.Parameter(files: files))], uses: uses)
    }

    private func answer(_ arguments: [String], by caller: SpotCaller, stdin: String = "") async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(images: Pictures()), places: .test(["OPENSPOT_CONFIG": folder.appendingPathComponent("config").path]), runs: runs)
        let request = CommandRequest(arguments: arguments, folder: folder.path, caller: caller)
        let work = try XCTUnwrap(api.work(for: try XCTUnwrap(api.call(of: request)), request: request, stdin: DataStream(stdin)))
        return await work()
    }

    private func unread(_ file: URL) -> String {
        "Openspot keeps List from reading \(file.path). Add its folder to `files` in its spot.toml.\n"
    }

    private func unwritten(_ file: URL) -> String {
        "Openspot keeps List from writing \(file.path). Name a file in its data folder or a temp folder, or add its folder to `files` in its spot.toml.\n"
    }

    func testAPictureThatASpotMayNotReadIsNotReadForIt() async throws {
        let caller = runs.callers.issue(for: spot(uses: [.timeline]))

        let text = try await answer(["image", "text", secret.path], by: caller)
        let codes = try await answer(["image", "codes", secret.path], by: caller)
        let added = try await answer(["timeline", "add", "text=a", "picture=\(secret.path)"], by: caller)

        XCTAssertEqual([text.errors, codes.errors, added.errors], Array(repeating: unread(secret), count: 3))
        XCTAssertEqual([text.output, added.output], ["", ""])
    }

    func testAPictureInTheFolderOfTheCallIsRead() async throws {
        try Data("own".utf8).write(to: folder.appendingPathComponent("own.png"))
        let caller = runs.callers.issue(for: spot())

        let text = try await answer(["image", "text", "own.png"], by: caller)

        XCTAssertEqual(text.output, "own\n", text.errors)
    }

    func testAPictureOfAnEntryIsWrittenOnlyWhereTheSpotMayWrite() async throws {
        let caller = runs.callers.issue(for: spot(uses: [.timeline]))
        let id = try await answer(["timeline", "add", "text=a"], by: caller).output.trimmingCharacters(in: .newlines)
        _ = try await answer(["timeline", "picture", id, "--add"], by: caller, stdin: "PNG")
        let away = outside.appendingPathComponent("away.png")

        let refused = try await answer(["timeline", "picture", id, away.path], by: caller)
        let kept = try await answer(["timeline", "picture", id, "kept.png"], by: caller)

        XCTAssertEqual(refused.errors, unwritten(away))
        XCTAssertFalse(FileManager.default.fileExists(atPath: away.path))
        XCTAssertEqual(kept.code, 0, kept.errors)
        XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent("kept.png")), Data("PNG".utf8))
    }

    func testAFileThatThePersonGaveTheCallIsRead() async throws {
        let dropped = Spot(id: "list", name: "List", url: folder.appendingPathComponent("list.js"), dataName: "list")
        let message = Message("openspot.show", inputs: [TextBlock.Field(key: "openspot.attachment", value: secret.path)])
        let caller = runs.callers.issue(for: dropped)
        let call = OpenCall(SpotRun.Call(message: message, key: SpotRun.showKey, purpose: .act(SpotRun.Act())), started: Date())
        caller.attach(call, as: SpotCaller.Request(call))

        let text = try await answer(["image", "text", secret.path], by: caller)
        let read = try await answer(["file", "read", secret.path], by: caller)

        XCTAssertEqual([text.output, read.output], ["secret\n", "secret"], text.errors + read.errors)
    }

    func testNoFilesSettingOpensTheVaultOrTheRoomOfAnotherSpot() async throws {
        let caller = runs.callers.issue(for: spot(files: ["~"]))
        let base = ProcessInfo.processInfo.environment
        let key = home.appendingPathComponent(".ssh/sp-\(UUID().uuidString.prefix(8))")
        let data = ScriptProcess.dataFolder(base: base, dataName: "other-\(UUID().uuidString.prefix(8))").standardizedFileURL
        let temp = ScriptProcess.tempFolder(base: base, dataName: data.lastPathComponent).standardizedFileURL
        for room in [data, temp] { try FileManager.default.createDirectory(at: room, withIntermediateDirectories: true) }
        addTeardownBlock { for room in [data, temp] { try? FileManager.default.removeItem(at: room) } }
        let (note, copy) = (data.appendingPathComponent("note.md"), temp.appendingPathComponent("copy.png"))
        for file in [note, copy] { try Data("theirs".utf8).write(to: file) }

        for file in [key, note, copy] {
            let written = try await answer(["file", "write", file.path], by: caller, stdin: "mine")
            let read = try await answer(["file", "read", file.path], by: caller)
            XCTAssertEqual(written.errors, unwritten(file))
            XCTAssertEqual(read.errors, unread(file))
        }
        XCTAssertEqual(try Data(contentsOf: note), Data("theirs".utf8))
    }
}
