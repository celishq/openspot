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
        let answer = try await call(["app", "backup", "."])

        XCTAssertEqual(answer.code, 0, answer.errors)
        let path = answer.output.trimmingCharacters(in: .newlines)
        XCTAssertTrue(path.hasPrefix(folder.standardizedFileURL.path + "/Openspot "), path)
        XCTAssertEqual(try String(contentsOf: URL(fileURLWithPath: path).appendingPathComponent("config.toml"), encoding: .utf8), "[keys]")
    }

    func testBackUpWithKeepLeavesOnlyTheNewestBackups() async throws {
        _ = try await call(["app", "backup", "."])
        let newest = try await call(["app", "backup", ".", "--keep", "1"])

        XCTAssertEqual(newest.code, 0, newest.errors)
        let left = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".openspot-backup") }
        XCTAssertEqual(left, [URL(fileURLWithPath: newest.output.trimmingCharacters(in: .newlines)).lastPathComponent])
    }

    func testRestoreAsksTouchIDThenHandsTheBackupToTheApp() async throws {
        let path = try await call(["app", "backup", folder.path]).output.trimmingCharacters(in: .newlines)

        await app.set(allows: false)
        let denied = try await call(["app", "restore", path])
        await app.set(allows: true)
        let allowed = try await call(["app", "restore", path])

        XCTAssertEqual(denied.errors, "Touch ID didn't pass, so Openspot restores nothing.\n")
        XCTAssertEqual(allowed.code, 0, allowed.errors)
        let asked = await app.asked
        XCTAssertEqual(asked, ["restore a backup", "restore a backup"])
        let restores = await app.restores
        XCTAssertEqual(restores, [Backup(url: URL(fileURLWithPath: path))])
    }

    func testRestoreOfAFolderThatIsNoBackupAsksNothing() async throws {
        let answer = try await call(["app", "restore", state.path])

        XCTAssertEqual(answer.code, 1)
        let asked = await app.asked
        XCTAssertEqual(asked, [])
    }

    func testOnlyYouAndOpenspotsOwnSpotsBackUpAndRestore() async throws {
        let other = spot(uses: [.app], isBuiltIn: false)

        let backup = try await call(["app", "backup", "."], from: other)
        let restore = try await call(["app", "restore", "x.openspot-backup"], from: other)
        let own = try await call(["app", "backup", "."], from: spot(uses: [.app], isBuiltIn: true))

        XCTAssertEqual(backup.errors, "Backup cannot back up Openspot. Only you can, with Backup or `openspot app backup` in Terminal.\n")
        XCTAssertEqual(restore.errors, "Backup cannot restore a backup. Only you can, with Backup or `openspot app restore` in Terminal.\n")
        XCTAssertEqual(own.code, 0, own.errors)
    }
}
