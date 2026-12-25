import Foundation

public struct HubStoreSpot: Equatable, Sendable {
    public let spot: Spot
    public var standing = HubStanding()
    public var isInstalled = false
    public var level: SpotLevel?
    public var published: Date?
    var listing: SpotListing?
    public var removalRight: StoreRemovals.Right?
    public var proposal: Proposal?

    init(_ spot: Spot) {
        self.spot = spot
    }

    var offer: HubOffer? {
        if let proposal { return if case .judged(let verdict) = proposal.state { .judged(verdict) } else { .approve } }
        return isInstalled ? standing.offer ?? .openInSpots : .get
    }

    var mark: HubMark {
        standing.hasUpdate ? .update : isInstalled ? .installed : .get
    }
}
