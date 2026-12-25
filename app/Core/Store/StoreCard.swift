import Foundation

public struct StoreCard: Identifiable, Equatable, Sendable {
    public let id: String
    public let spot: Spot
    public let copy: SpotCopy
    public let samples: SpotSamples
    public let author: String?
    public let version: Int?
    public let updated: String?
    public let published: Date?
    var listing: SpotListing?
    public internal(set) var ownership = SpotOwnership.others

    init(id: String, spot: Spot, copy: SpotCopy, author: String? = nil, version: Int? = nil, updated: String? = nil, published: Date? = nil, listing: SpotListing? = nil, drawsViews: Bool = true) {
        self.id = id
        self.spot = spot
        self.copy = copy
        self.author = author
        self.version = version
        self.updated = updated
        self.published = published
        self.listing = listing
        samples = SpotSamples.read(of: spot, count: 1, drawsViews: drawsViews)
    }
}
