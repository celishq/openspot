import Foundation
@testable import OpenspotCore

extension SpotPackage {
    func proven(spot: String = "t1", words: [String] = DemoAccount.alice.words, over base: SpotProof? = nil, at date: Date = Date()) throws -> SpotPackage {
        let proof = try signed(spot: spot, over: base, by: AccountChain.derive(from: words, through: 0), key: AccountKey(words: words), handle: "tester@handles.test", at: date)
        return proving(proof, blob: { _ in nil })
    }
}
