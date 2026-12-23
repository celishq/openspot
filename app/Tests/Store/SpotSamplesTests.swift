import XCTest
@testable import OpenspotCore

final class SpotSamplesTests: XCTestCase {
    func testEachSampleIsWhatItsSpotPrintsForItsState() async throws {
        let folder = try temporaryFolder()

        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/bin/sh"), arguments: [Repo.root.appendingPathComponent("scripts/samples.sh").path, folder.path], base: TestEnvironment.values)

        let spots = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
        XCTAssertFalse(spots.isEmpty)
        for spot in spots {
            let kept = try XCTUnwrap(["store", "admin"].map { Repo.root.appendingPathComponent("\($0)/\(spot).spot/samples") }.first { FileManager.default.fileExists(atPath: $0.path) }, spot)
            let names = try FileManager.default.contentsOfDirectory(atPath: kept.path).sorted()
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent(spot).path).sorted(), names, spot)
            for name in names {
                let printed = try String(contentsOf: folder.appendingPathComponent("\(spot)/\(name)"), encoding: .utf8)
                XCTAssertEqual(printed, try String(contentsOf: kept.appendingPathComponent(name), encoding: .utf8), "Run make samples to save what \(spot) prints into \(name).")
                XCTAssertEqual(FrameCheck(text: printed).partFaults.filter { $0.contains("unknown class") }, [], "\(spot)/\(name)")
            }
        }
    }
}
