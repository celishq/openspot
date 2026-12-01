import Foundation

public struct SpotSamples: Equatable, Sendable {
    public let forms: [SampleForms]
    public let face: ViewTree
    public let size: SpotSize
    public let drawsCard: Bool

    init(_ all: [SpotSample], spot: Spot) {
        forms = all.map(SampleForms.init)
        face = all.first?.frame.face ?? .empty
        size = ([spot.size] + SpotSize.all).first(where: face.draws) ?? .strip
        drawsCard = SpotSize.all.contains(where: face.draws)
    }

    static func read(of spot: Spot, count: Int = .max) -> SpotSamples {
        SpotSamples(SpotSample.read(in: spot.folder, kinds: spot.kinds, count: count), spot: spot)
    }
}
