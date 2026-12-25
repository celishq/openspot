import XCTest
@testable import OpenspotCore

final class FileCallTests: XCTestCase {
    private func answer(_ arguments: [String], in folder: URL, acts: Acts) async throws -> CommandAnswer {
        let mac = Mac(
            openFiles: { files in acts.keep("open " + files.map { $0.isFileURL ? $0.lastPathComponent : $0.absoluteString }.joined(separator: " ")) },
            revealFiles: { files in acts.keep("reveal " + files.map(\.lastPathComponent).joined(separator: " ")) }
        )
        let api = CommandAPI(mac: mac, places: .test(["OPENSPOT_CONFIG": folder.path]))
        return try await XCTUnwrap(api.work(for: .test(arguments, in: ["PWD": folder.path])))()
    }

    func testFileOpenOpensEachFileAndRevealShowsThemInFinder() async throws {
        let folder = try temporaryFolder()
        try "a".write(to: folder.appendingPathComponent("a.txt"), atomically: true, encoding: .utf8)
        try "b".write(to: folder.appendingPathComponent("b.pdf"), atomically: true, encoding: .utf8)
        let acts = Acts()

        let opened = try await answer(["file", "open", "a.txt", folder.appendingPathComponent("b.pdf").path], in: folder, acts: acts)
        let revealed = try await answer(["file", "open", "--reveal", "a.txt", "b.pdf"], in: folder, acts: acts)

        XCTAssertEqual([opened.code, revealed.code], [0, 0])
        XCTAssertEqual(acts.all, ["open a.txt b.pdf", "reveal a.txt b.pdf"])
    }

    func testFileOpenOpensAPaneOfSystemSettingsAndALink() async throws {
        let folder = try temporaryFolder()
        let acts = Acts()

        let pane = try await answer(["file", "open", "x-apple.systempreferences:com.apple.Localization-Settings.extension"], in: folder, acts: acts)
        let page = try await answer(["file", "open", "https://example.com/?secret=1"], in: folder, acts: acts)

        XCTAssertEqual([pane.code, page.code], [0, 0])
        XCTAssertEqual(acts.all, ["open x-apple.systempreferences:com.apple.Localization-Settings.extension", "open https://example.com/?secret=1"])
    }

    func testFileOpenOfAMissingFileFailsAndOpensNothing() async throws {
        let folder = try temporaryFolder()
        try "a".write(to: folder.appendingPathComponent("a.txt"), atomically: true, encoding: .utf8)
        let acts = Acts()

        let missing = try await answer(["file", "open", "a.txt", "gone.txt"], in: folder, acts: acts)

        XCTAssertNotEqual(missing.code, 0)
        XCTAssertEqual(missing.errors, "Openspot cannot find gone.txt. Check the path, or copy the file again.\n")
        XCTAssertEqual(acts.all, [])
    }

    func testOnlyAMissingFileEndsWithCodeOne() async throws {
        let folder = try temporaryFolder()
        let locked = folder.appendingPathComponent("locked.txt")
        try "a".write(to: locked, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: locked.path)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("place"), withIntermediateDirectories: true)

        let missing = try await answer(["file", "read", "gone.txt"], in: folder, acts: Acts())
        let shut = try await answer(["file", "read", "locked.txt"], in: folder, acts: Acts())
        let place = try await answer(["file", "read", "place"], in: folder, acts: Acts())

        XCTAssertEqual(missing.code, 1)
        XCTAssertEqual(missing.errors, "Openspot cannot find gone.txt. Check the path, or copy the file again.\n")
        XCTAssertEqual([shut.code, place.code], [6, 6])
        XCTAssertTrue(shut.errors.hasPrefix("Openspot cannot read locked.txt. "), shut.errors)
        XCTAssertTrue(place.errors.hasPrefix("Openspot cannot read place. "), place.errors)
    }

    @MainActor
    func testASpotWritesAndReadsInItsDataFolderAndNeedsFilesToReachYourFolders() async throws {
        let folder = try temporaryFolder()
        let runs = SpotRuns()
        let fenced = runs.callers.issue(for: Spot(id: "list", name: "List", url: folder.appendingPathComponent("list.js"), dataName: "list"))
        let free = runs.callers.issue(for: Spot(id: "notes", name: "Notes", url: folder.appendingPathComponent("notes.js"), dataName: "notes", settings: [Manifest.Setting(Manifest.Parameter(files: ["~"]))]))
        let api = CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.appendingPathComponent("config").path]), runs: runs)
        let home = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["HOME"], "the test scheme gives a private home"), isDirectory: true).standardizedFileURL
        let data = URL(fileURLWithPath: try XCTUnwrap(ScriptProcess.environment(base: ProcessInfo.processInfo.environment, app: "", dataName: "list")["OPENSPOT_DATA"]), isDirectory: true).standardizedFileURL
        let outside = home.appendingPathComponent("Documents/fc-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: outside) }
        func answer(_ arguments: [String], _ caller: SpotCaller, stdin: String = "") async throws -> CommandAnswer {
            let request = CommandRequest(arguments: arguments, folder: folder.path, caller: caller)
            let work = try XCTUnwrap(api.work(for: try XCTUnwrap(api.call(of: request)), request: request, stdin: DataStream(stdin)))
            return await work()
        }
        let shelf = "lists-\(UUID().uuidString.prefix(8))"
        let own = data.appendingPathComponent("\(shelf)/Wishes.md").path
        let away = outside.appendingPathComponent("Wishes.md").path

        let kept = try await answer(["file", "write", own], fenced, stdin: "# Wishes\n")
        let read = try await answer(["file", "read", own], fenced)
        let refused = try await answer(["file", "write", away], fenced, stdin: "# Wishes\n")
        let allowed = try await answer(["file", "write", away], free, stdin: "# Notes\n")
        let readAway = try await answer(["file", "read", away], free)
        let unread = try await answer(["file", "read", away], fenced)
        let missing = try await answer(["file", "read", outside.appendingPathComponent("none.md").path], free)
        let relative = try await answer(["file", "read", "\(shelf)/Wishes.md"], fenced)
        let tilde = try await answer(["file", "read", "~/" + away.dropFirst(home.path.count + 1)], free)
        let gone = try await answer(["file", "write", outside.appendingPathComponent("gone/Wishes.md").path], free, stdin: "# Gone\n")

        XCTAssertEqual(kept.code, 0, kept.errors)
        XCTAssertEqual(read.output, "# Wishes\n")
        XCTAssertEqual(refused.errors, "Openspot keeps List from writing \(away). Name a file in its data folder or a temp folder, or add its folder to `files` in its spot.toml.\n")
        XCTAssertEqual(allowed.code, 0, allowed.errors)
        XCTAssertEqual(readAway.output, "# Notes\n")
        XCTAssertEqual(unread.errors, "Openspot keeps List from reading \(away). Add its folder to `files` in its spot.toml.\n")
        XCTAssertEqual(unread.code, 6)
        XCTAssertEqual(missing.code, 1)
        XCTAssertTrue(missing.errors.hasPrefix("Openspot cannot find "), missing.errors)
        XCTAssertEqual(relative.output, "# Wishes\n")
        XCTAssertEqual(tilde.output, "# Notes\n")
        XCTAssertNotEqual(gone.code, 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: outside.appendingPathComponent("gone").path))
        try? FileManager.default.removeItem(at: URL(fileURLWithPath: own).deletingLastPathComponent())
    }
    @MainActor
    func testFileRemoveMovesAFileToTheTrashAndWithForceDeletesIt() async throws {
        let folder = try temporaryFolder()
        let runs = SpotRuns()
        let fenced = runs.callers.issue(for: Spot(id: "list", name: "List", url: folder.appendingPathComponent("list.js"), dataName: "list"))
        let trashed = Acts()
        let name = "openspot-test-\(UUID().uuidString)"
        let places = AppPlaces(environment: ["OPENSPOT_CONFIG": folder.appendingPathComponent("config").path], home: folder, defaults: UserDefaults(suiteName: name) ?? .standard, trash: { trashed.keep($0.lastPathComponent) }, defaultConfig: nil, servers: .test)
        let api = CommandAPI(mac: Mac(), places: places, runs: runs)
        func answer(_ arguments: [String]) async throws -> CommandAnswer {
            let request = CommandRequest(arguments: arguments, folder: folder.path, caller: fenced)
            let work = try XCTUnwrap(api.work(for: try XCTUnwrap(api.call(of: request)), request: request))
            return await work()
        }
        let shelf = "remove-\(UUID().uuidString.prefix(8))"
        let data = URL(fileURLWithPath: try XCTUnwrap(ScriptProcess.environment(base: ProcessInfo.processInfo.environment, app: "", dataName: "list")["OPENSPOT_DATA"]), isDirectory: true).standardizedFileURL
        let place = data.appendingPathComponent(shelf, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: place) }
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try "a".write(to: place.appendingPathComponent("a.md"), atomically: true, encoding: .utf8)
        try "b".write(to: place.appendingPathComponent("b.md"), atomically: true, encoding: .utf8)
        let home = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["HOME"], "the test scheme gives a private home"), isDirectory: true).standardizedFileURL
        let away = home.appendingPathComponent("Documents/fr-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try FileManager.default.createDirectory(at: away, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: away) }
        let outside = away.appendingPathComponent("c.md")
        try "c".write(to: outside, atomically: true, encoding: .utf8)

        let soft = try await answer(["file", "remove", "\(shelf)/a.md"])
        let hard = try await answer(["file", "remove", "\(shelf)/b.md", "--force"])
        let missing = try await answer(["file", "remove", "\(shelf)/none.md"])
        let whole = try await answer(["file", "remove", shelf, "--force"])
        let refused = try await answer(["file", "remove", outside.path])

        XCTAssertEqual([soft.code, hard.code], [0, 0], soft.errors + hard.errors)
        XCTAssertEqual(trashed.all, ["a.md"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: place.appendingPathComponent("b.md").path))
        XCTAssertEqual(missing.errors, "Openspot cannot find \(shelf)/none.md. Check the path, or copy the file again.\n")
        XCTAssertEqual(whole.errors, "Openspot removes only a file, and \(place.path) is a folder. Name a file in it.\n")
        XCTAssertTrue(FileManager.default.fileExists(atPath: place.path))
        XCTAssertEqual(refused.errors, "Openspot keeps List from writing \(outside.path). Name a file in its data folder or a temp folder, or add its folder to `files` in its spot.toml.\n")
        XCTAssertTrue(FileManager.default.fileExists(atPath: outside.path))
    }
}
