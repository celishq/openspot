import XCTest
@testable import OpenspotCore

final class StoreProofTests: XCTestCase {
    func testNoCoreSpotIsSignedSinceTheAppSignsIt() throws {
        let core = Repo.root.appendingPathComponent("core", isDirectory: true)
        let signed = try FileManager.default.contentsOfDirectory(atPath: core.path).filter { FileManager.default.fileExists(atPath: core.appendingPathComponent($0).appendingPathComponent(SpotProof.folder).path) }

        XCTAssertEqual(signed, [])
    }

    func testEachSpotOfTheBuiltInStoreVerifies() throws {
        let store = Repo.root.appendingPathComponent("store", isDirectory: true)
        let spots = try FileManager.default.contentsOfDirectory(atPath: store.path).filter { $0.hasSuffix(".\(SpotPackage.fileExtension)") }.sorted()
        let signed = spots.filter { FileManager.default.fileExists(atPath: store.appendingPathComponent($0).appendingPathComponent(SpotProof.folder).path) }
        if signed.isEmpty { throw XCTSkip("No spot of store/ is signed yet. Run `make store-sign` with the project's account and commit the result.") }

        for spot in spots {
            let package = try SpotPackage(contentsOf: store.appendingPathComponent(spot))
            let proof = try XCTUnwrap(package.proof, "\(spot) is not signed")
            XCTAssertEqual(package.changedSources(since: proof.last), [], "\(spot) changed after it was signed")
        }
    }
}
