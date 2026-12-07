import Foundation

public struct StoreCard: Identifiable, Equatable, Sendable {
    public let id: String
    public let spot: Spot
    public let mark: StoreMark?
    public let samples: SpotSamples
    public let author: String?

    init(id: String, spot: Spot, mark: StoreMark?, author: String? = nil) {
        self.id = id
        self.spot = spot
        self.mark = mark
        self.author = author
        samples = SpotSamples.read(of: spot, count: 1)
    }
}
