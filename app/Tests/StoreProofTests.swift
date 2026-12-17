import XCTest
@testable import OpenspotCore

final class StoreProofTests: XCTestCase {
    func testEachSpotOfTheBuiltInStoreVerifies() throws {
        try verify("store")
    }

    func testEachCoreSpotVerifies() throws {
        try verify("core")
    }

    private func verify(_ name: String) throws {
        let store = Repo.root.appendingPathComponent(name, isDirectory: true)
        let spots = try FileManager.default.contentsOfDirectory(atPath: store.path).filter { $0.hasSuffix(".\(SpotPackage.fileExtension)") && $0 != "openspot.spot" }.sorted()
        let signed = spots.filter { FileManager.default.fileExists(atPath: store.appendingPathComponent($0).appendingPathComponent(SpotProof.folder).path) }
        if signed.isEmpty { throw XCTSkip("No spot of \(name)/ is signed yet. Run `make store-sign` with the project's account and commit the result.") }

        for spot in spots {
            let package = try SpotPackage(contentsOf: store.appendingPathComponent(spot))
            let proof = try XCTUnwrap(package.proof, "\(spot) is not signed")
            XCTAssertEqual(package.changedSources(since: proof.last), [], "\(spot) changed after it was signed")
        }
    }
}
