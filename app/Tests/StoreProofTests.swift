import XCTest
@testable import OpenspotCore

final class StoreProofTests: XCTestCase {
    func testEachSpotOfTheBuiltInStoreVerifies() throws {
        let store = Repo.root.appendingPathComponent("store", isDirectory: true)
        let spots = try FileManager.default.contentsOfDirectory(atPath: store.path).filter { $0.hasSuffix(".\(SpotPackage.fileExtension)") }.sorted()
        let signed = spots.filter { FileManager.default.fileExists(atPath: store.appendingPathComponent($0).appendingPathComponent(SpotProof.folder).path) }
        if signed.isEmpty { throw XCTSkip("No spot of store/ is signed yet. Run `make sign-store` with the project's account and commit the result.") }

        for spot in spots {
            XCTAssertNoThrow(try SpotPackage(contentsOf: store.appendingPathComponent(spot)).checkedProof(), "\(spot) does not verify")
        }
    }
}
