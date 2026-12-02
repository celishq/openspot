import XCTest
@testable import OpenspotCore

final class JunkSamplesTests: XCTestCase {
    func testEachSampleIsWhatTheScriptPrintsForItsState() async throws {
        let folder = try temporaryFolder()
        let samples = Repo.root.appendingPathComponent("store/junk.spot/samples")
        let script = Repo.root.appendingPathComponent("scripts/junk-samples.sh")

        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/bin/sh"), arguments: [script.path, folder.path], base: TestEnvironment.values)

        let names = try FileManager.default.contentsOfDirectory(atPath: samples.path).sorted()
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted(), names)
        for name in names {
            XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8), try String(contentsOf: samples.appendingPathComponent(name), encoding: .utf8), name)
        }
    }
}
