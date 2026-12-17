import XCTest
@testable import OpenspotCore

final class CoreProofTests: XCTestCase {
    func testNoCoreSpotIsSignedSinceTheAppSignsIt() throws {
        let core = Repo.root.appendingPathComponent("core", isDirectory: true)
        let signed = try FileManager.default.contentsOfDirectory(atPath: core.path).filter { FileManager.default.fileExists(atPath: core.appendingPathComponent($0).appendingPathComponent(SpotProof.folder).path) }

        XCTAssertEqual(signed, [])
    }
}
