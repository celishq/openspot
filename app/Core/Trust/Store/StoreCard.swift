import Foundation

public struct StoreCard: Identifiable, Equatable, Sendable {
    public let id: String
    public let spot: Spot
    public let mark: StoreMark?
    public let samples: SpotSamples
    public let author: String?
    public let version: String?
    public let updated: String?
    public let published: Date?

    init(id: String, spot: Spot, mark: StoreMark?, author: String? = nil, version: String? = nil, updated: String? = nil, published: Date? = nil) {
        self.id = id
        self.spot = spot
        self.mark = mark
        self.author = author
        self.version = version
        self.updated = updated
        self.published = published
        samples = SpotSamples.read(of: spot, count: 1)
    }
}
