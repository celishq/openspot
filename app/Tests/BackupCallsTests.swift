import XCTest
@testable import OpenspotCore

@MainActor
final class BackupCallsTests: XCTestCase {
    private var state: URL!
    private var folder: URL!
    private var runs: SpotRuns!
    private var app: FakeRunningApp!
    private var api: CommandAPI!

    override func setUp() async throws {
        state = try temporaryFolder()
        folder = try temporaryFolder()
        runs = SpotRuns()
        app = FakeRunningApp()
        api = CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": state.path]), app: app, runs: runs)
        try Data("[keys]".utf8).write(to: state.appendingPathComponent("config.toml"))
    }

    private func spot(uses: Set<SpotUse>, isBuiltIn: Bool) -> Spot {
        let spot = Spot(id: "openspot/backup", name: "Backup", url: folder.appendingPathComponent("backup.sh"), dataName: "backup", uses: uses)
        return isBuiltIn ? spot.builtIn() : spot
    }

    private func call(_ arguments: [String], from spot: Spot? = nil, in place: URL? = nil) async throws -> CommandAnswer {
        let request = CommandRequest(arguments: arguments, folder: (place ?? folder).path, caller: spot.map { runs.callers.issue(for: $0) })
        let parsed = api.admit(try XCTUnwrap(api.call(of: request)), request: request)
        let work = try XCTUnwrap(api.work(for: parsed, request: request, input: { "" }))
        return await work()
    }

    func testBackUpPrintsThePathOfTheBackupItWrote() async throws {
        let answer = try await call(["state", "backup", "."])

        XCTAssertEqual(answer.code, 0, answer.errors)
        let path = answer.output.trimmingCharacters(in: .newlines)
        XCTAssertTrue(path.hasPrefix(folder.standardizedFileURL.path + "/Openspot "), path)
        XCTAssertEqual(try String(contentsOf: URL(fileURLWithPath: path).appendingPathComponent("config.toml"), encoding: .utf8), "[keys]")
    }

    func testBackUpWithKeepLeavesOnlyTheNewestBackups() async throws {
        _ = try await call(["state", "backup", "."])
        let newest = try await call(["state", "backup", ".", "--keep", "1"])

        XCTAssertEqual(newest.code, 0, newest.errors)
        let left = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".openspot-backup") }
        XCTAssertEqual(left, [URL(fileURLWithPath: newest.output.trimmingCharacters(in: .newlines)).lastPathComponent])
    }

    func testBackupsListsEachBackupNewestFirst() async throws {
        let first = try await call(["state", "backup", "."]).output.trimmingCharacters(in: .newlines)
        let second = try await call(["state", "backup", "."]).output.trimmingCharacters(in: .newlines)

        let answer = try await call(["state", "backups", "."])

        XCTAssertEqual(answer.code, 0, answer.errors)
        let resolved = { (path: String) in URL(fileURLWithPath: path).resolvingSymlinksInPath().path }
        let paths = answer.output.split(separator: "\n").filter { $0.hasPrefix("path=") }.map { resolved(String($0.dropFirst(5))) }
        XCTAssertEqual(paths, [second, first].map(resolved))
        XCTAssertTrue(answer.output.contains("version="), answer.output)
    }

    func testRestoreAsksTouchIDThenHandsTheBackupToTheApp() async throws {
        let path = try await call(["state", "backup", folder.path]).output.trimmingCharacters(in: .newlines)

        await app.set(allows: false)
        let denied = try await call(["state", "restore", path])
        await app.set(allows: true)
        let allowed = try await call(["state", "restore", path])

        XCTAssertEqual(denied.errors, "Touch ID didn't pass, so Openspot restores nothing.\n")
        XCTAssertEqual(allowed.code, 0, allowed.errors)
        let asked = await app.asked
        XCTAssertEqual(asked, ["restore a backup", "restore a backup"])
        let restores = await app.restores
        XCTAssertEqual(restores, [Backup(url: URL(fileURLWithPath: path))])
    }

    func testRestoreOfAFolderThatIsNoBackupAsksNothing() async throws {
        let answer = try await call(["state", "restore", state.path])

        XCTAssertEqual(answer.code, 1)
        let asked = await app.asked
        XCTAssertEqual(asked, [])
    }

    func testOnlyYouAndOpenspotsOwnSpotsBackUpAndRestore() async throws {
        let other = spot(uses: [.app], isBuiltIn: false)

        let backup = try await call(["state", "backup", "."], from: other)
        let restore = try await call(["state", "restore", "x.openspot-backup"], from: other)
        let own = try await call(["state", "backup", "."], from: spot(uses: [.app], isBuiltIn: true))

        XCTAssertEqual(backup.errors, "Backup cannot back up Openspot. Only you can, in Openspot or with `openspot state backup` in Terminal.\n")
        XCTAssertEqual(restore.errors, "Backup cannot restore a backup. Only you can, in Openspot or with `openspot state restore` in Terminal.\n")
        XCTAssertEqual(own.code, 0, own.errors)
    }
}
