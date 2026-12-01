import Foundation
@testable import OpenspotCore

extension SpotPackage {
    static let testWords = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about".split(separator: " ").map(String.init)

    func proven(spot: String = "t1", words: [String] = testWords, over base: SpotProof? = nil) throws -> SpotPackage {
        let proof = try signed(spot: spot, over: base, by: AccountChain.derive(from: words, through: 0), key: AccountKey(words: words), handle: "tester@handles.test")
        return proving(proof, blob: { _ in nil })
    }
}
