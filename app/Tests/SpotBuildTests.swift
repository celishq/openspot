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
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: root.path), input: { "" })))()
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

    func testABuildThatFailsIsAFaultOfTheCheckWithItsLastLine() async throws {
        try "main = \"cups\"\nbuild = \"echo 'cups.c:1: error: no cups' >&2; exit 1\"\n".write(to: cups.appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)

        let findings = await SpotCheck(folder: SpotsFolder(url: spots)).findings()
        let built = try await call(["spot", "build", "cups"])

        XCTAssertEqual(findings.map(\.fault), ["The build of cups failed: cups.c:1: error: no cups"])
        XCTAssertEqual(built.code, 1)
        XCTAssertEqual(built.errors, "The build of cups failed: cups.c:1: error: no cups\n")
    }
}
