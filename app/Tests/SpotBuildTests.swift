import XCTest
@testable import OpenspotCore

@MainActor
final class SpotBuildTests: XCTestCase {
    private var root: URL!
    private var places: AppPlaces!

    private var spots: URL { root.appendingPathComponent("spots", isDirectory: true) }
    private var cups: URL { spots.appendingPathComponent("cups.spot", isDirectory: true) }
    private var count: URL { root.appendingPathComponent("builds") }

    override func setUp() async throws {
        root = try temporaryFolder()
        places = .test(["OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": spots.path])
        try FileManager.default.createDirectory(at: cups, withIntermediateDirectories: true)
        try "main = \"cups\"\nbuild = \"echo built >> '\(count.path)'; cp cups.src cups; chmod +x cups\"\ntitle = \"Cups\"\n".write(to: cups.appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)
        try "#!/bin/sh\necho 'item=t'\necho 'title=Cups'\n".write(to: cups.appendingPathComponent("cups.src"), atomically: true, encoding: .utf8)
    }

    private func call(_ words: [String]) async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(), places: places, app: FakeRunningApp())
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: root.path))))()
    }

    private var builds: Int {
        ((try? String(contentsOf: count, encoding: .utf8)) ?? "").split(separator: "\n").count
    }

    private func age(_ file: String, by seconds: TimeInterval) throws {
        let url = cups.appendingPathComponent(file)
        let date = try XCTUnwrap(try FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date)
        try FileManager.default.setAttributes([.modificationDate: date.addingTimeInterval(seconds)], ofItemAtPath: url.path)
    }

    func testSpotBuildRunsTheBuildOnlyWhenAFileIsNewerThanTheProgram() async throws {
        let first = try await call(["spot", "build", "cups"])
        let again = try await call(["spot", "build", "cups"])
        try age("cups.src", by: 60)
        let changed = try await call(["spot", "build", "cups"])

        XCTAssertEqual(first.code, 0, first.errors)
        XCTAssertEqual(first.output, "Built Cups.\n")
        XCTAssertEqual(again.output, "Cups is built already.\n")
        XCTAssertEqual(changed.output, "Built Cups.\n")
        XCTAssertEqual(builds, 2)
    }

    func testTheBuildScriptOfTheRepoSeesANewerFileThroughAPathWithDots() throws {
        let script = Repo.root.appendingPathComponent("scripts/spot-build.sh").path
        let spot = root.path + "/spots/../spots/cups.spot"
        func build() throws -> Int32 {
            try URL(fileURLWithPath: "/bin/sh").run([script, spot], environment: ["PATH": "/usr/bin:/bin"], in: root).code
        }

        XCTAssertEqual(try build(), 0)
        XCTAssertEqual(try build(), 0)
        XCTAssertEqual(builds, 1)
        try age("cups.src", by: 60)
        XCTAssertEqual(try build(), 0)
        XCTAssertEqual(builds, 2)
    }

    func testSpotBuildOfAFolderRunsItsBuild() async throws {
        let answer = try await call(["spot", "build", "spots/cups.spot"])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(answer.output, "Built Cups.\n")
        XCTAssertEqual(builds, 1)
    }

    func testALoadNeverRunsTheBuild() throws {
        let scan = try SpotsFolder(url: spots).scan()

        XCTAssertEqual(scan.scripts.map(\.id), [])
        XCTAssertEqual(builds, 0)
    }

    func testCheckRunsEachBuildThatIsDueAndThenLoadsTheSpot() async throws {
        let findings = await SpotCheck(folder: SpotsFolder(url: spots)).findings()
        let again = await SpotCheck(folder: SpotsFolder(url: spots)).findings()

        XCTAssertEqual(findings, [])
        XCTAssertEqual(again, [])
        XCTAssertEqual(builds, 1)
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: cups.appendingPathComponent("cups").path))
    }

    private var store: URL { root.appendingPathComponent("store", isDirectory: true) }

    private static let thin = "printf '\\317\\372\\355\\376\\014\\000\\000\\001' > cups; chmod +x cups"

    private func signIn(_ account: DemoAccount) throws {
        try places.account.keep(AccountRecord(key: account.key(), isBackedUp: true, handle: account.handle))
    }

    private func write(main: String = "cups", build: String?) throws {
        let line = build.map { "build = \"\($0.replacingOccurrences(of: "\\", with: "\\\\"))\"\n" } ?? ""
        try "main = \"\(main)\"\n\(line)title = \"Cups\"\n".write(to: cups.appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)
    }

    func testAShareRunsTheBuildThatIsDueAndAForkBuildsAgain() async throws {
        try signIn(.alice)
        try "id = \"cups\"\n\(try String(contentsOf: cups.appendingPathComponent(Manifest.fileName), encoding: .utf8))".write(to: cups.appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)
        _ = try await call(["spot", "build", "cups"])
        try age("cups", by: -60)

        let first = try await call(["spot", "publish", "cups", store.path])
        let again = try await call(["spot", "publish", "cups", store.path])
        XCTAssertEqual(first.code, 0, first.errors + first.output)
        try FileManager.default.copyItem(at: store.appendingPathComponent("cups.spot/\(SpotProof.folder)"), to: cups.appendingPathComponent(SpotProof.folder))
        try signIn(.bob)
        let fork = try await call(["spot", "publish", "cups", root.appendingPathComponent("forks").path])

        XCTAssertEqual(first.code, 0, first.errors)
        XCTAssertEqual(again.code, 0, again.errors)
        XCTAssertEqual(fork.code, 0, fork.errors)
        XCTAssertEqual(builds, 3)
    }

    func testAShareFailsOnAProgramWithNoBuild() async throws {
        try signIn(.alice)
        try write(build: Self.thin)
        _ = try await call(["spot", "build", "cups"])
        try write(build: nil)

        let shared = try await call(["spot", "publish", "cups", store.path])
        let findings = await SpotCheck(folder: SpotsFolder(url: spots)).findings()

        XCTAssertEqual(shared.code, 1)
        XCTAssertEqual(shared.errors, "Cups holds the program cups and no build that makes it from its source. Name the command that builds it in build of its spot.toml.\n")
        XCTAssertTrue(findings.map(\.fault).contains("Cups holds the program cups and no build that makes it from its source. Name the command that builds it in build of its spot.toml."), "\(findings)")
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.path))
    }

    func testAShareFailsOnAProgramForOneKindOfMac() async throws {
        try signIn(.alice)
        try write(build: Self.thin)
        _ = try await call(["spot", "build", "cups"])

        let shared = try await call(["spot", "publish", "cups", store.path])

        XCTAssertEqual(shared.code, 1)
        XCTAssertEqual(shared.errors, "The program cups of Cups runs only on Macs with Apple chips. Build it for arm64 and x86_64, and join the two with lipo.\n")
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.path))
    }

    func testABuildThatFailsIsAFaultOfTheCheckWithItsLastLine() async throws {
        try "main = \"cups\"\nbuild = \"echo 'cups.c:1: error: no cups' >&2; exit 1\"\n".write(to: cups.appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)

        let findings = await SpotCheck(folder: SpotsFolder(url: spots)).findings()
        let built = try await call(["spot", "build", "cups"])

        XCTAssertEqual(findings.map(\.fault), ["The build of cups failed: cups.c:1: error: no cups"])
        XCTAssertEqual(built.code, 1)
        XCTAssertEqual(built.errors, "The build of cups failed: cups.c:1: error: no cups\n")
    }

    func testABuildPastItsLimitSaysItTookTooLongAndNotItsLastWarning() async throws {
        let command = ShellCommand(text: "echo 'warning: an old call' >&2; exec sleep 60", folder: root, limit: 0.3)

        do {
            try await command.run(failing: "The build of cups")
            XCTFail("the build outlived its limit")
        } catch {
            let reason = SpotError.reason(of: error)
            XCTAssertTrue(reason.hasPrefix("The build of cups failed: "), reason)
            XCTAssertTrue(reason.hasSuffix(SpotError.reason(of: SpotError.timedOut)), reason)
        }
    }

    func testAViewBuildPastItsLimitFails() async throws {
        let tools = try FakeViewTools(folder: root).write(compiler: "sleep 5\n" + FakeViewTools.writes)
        let build = SwiftBuild(tools: tools, limit: 1)

        do {
            _ = try await build.output(of: [], flags: [], kinds: [nil], toolsFault: nil, fault: "The view of cups does not build.", macOS: .oldest)
            XCTFail("the build outlived its limit")
        } catch {
            XCTAssertEqual(SpotError.reason(of: error), "The view of cups does not build. " + SpotError.reason(of: SpotError.timedOut))
        }
    }
}
