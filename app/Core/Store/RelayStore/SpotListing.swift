import Foundation

struct SpotListing: Hashable, Sendable {
    let spot, account: String

    init(spot: String, account: String) {
        self.spot = spot
        self.account = account
    }

    init(_ release: StoreRelease) {
        self.init(spot: release.last.spot, account: release.proof.owner.id)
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
