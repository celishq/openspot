import Foundation

public struct SpotListing: Codable, Hashable, Sendable {
    let spot, account: String

    init(spot: String, account: String) {
        self.spot = spot
        self.account = account
    }

    init(_ release: StoreRelease) {
        self.init(release.proof)
    }

    init(_ proof: SpotProof) {
        self.init(spot: proof.last.spot, account: proof.owner.id)
    }

    static func newest(_ releases: [StoreRelease]) -> [SpotListing: StoreRelease] {
        var newest: [SpotListing: StoreRelease] = [:]
        for release in releases {
            let listing = SpotListing(release)
            if newest[listing].map({ ($0.last.version, $0.event.createdAt) < (release.last.version, release.event.createdAt) }) ?? true { newest[listing] = release }
        }
        return newest
    }
}
