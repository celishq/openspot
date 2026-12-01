import Foundation

public struct SpotSamples: Equatable, Sendable {
    public let all: [SpotSample]
    public let face: ViewTree
    public let size: SpotSize
    public let drawsCard: Bool
    public let shots: [StoreShot]
    public let mainShot: StoreShot?

    init(_ all: [SpotSample], spot: Spot) {
        self.all = all
        face = all.first?.frame.face ?? .empty
        size = ([spot.size] + SpotSize.all).first(where: face.draws) ?? .strip
        drawsCard = SpotSize.all.contains(where: face.draws)
        shots = StoreShot.all(of: all)
        mainShot = StoreShot.main(of: shots, size: size)
    }

    static func read(of spot: Spot, count: Int = .max) -> SpotSamples {
        SpotSamples(SpotSample.read(in: spot.folder, kinds: spot.kinds, count: count), spot: spot)
    }
}
