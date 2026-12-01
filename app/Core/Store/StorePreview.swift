import Foundation

public struct StorePreview: Equatable, Sendable {
    public let face: ViewTree
    public let size: SpotSize
    public let drawsCard: Bool

    public init(face: ViewTree, spot: Spot) {
        self.face = face
        size = ([spot.size] + SpotSize.all).first(where: face.draws) ?? .strip
        drawsCard = SpotSize.all.contains(where: face.draws)
    }

    init(of spot: Spot) {
        self.init(face: SpotSample.read(of: spot, count: 1).first?.frame.face ?? .empty, spot: spot)
    }
}
