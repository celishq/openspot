import Foundation

public struct HubStoreSpot: Equatable, Sendable {
    public let spot: Spot
    public var status = HubStatus()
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
        return isInstalled ? status.offer ?? .openInSpots : .get
    }

    var mark: HubMark {
        status.hasUpdate ? .update : isInstalled ? .installed : .get
    }
}
