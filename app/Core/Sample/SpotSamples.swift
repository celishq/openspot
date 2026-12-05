import Foundation

public struct SpotSamples: Equatable, Sendable {
    public let all: [SpotSample]
    public let face: ViewTree
    public let size: SpotSize
    public let drawsCard: Bool

    init(_ all: [SpotSample], spot: Spot) {
        self.all = all
        face = all.first?.frame.face ?? .empty
        size = ([spot.size] + SpotSize.all).first(where: face.draws) ?? .strip
        drawsCard = SpotSize.all.contains(where: face.draws)
    }

    public var first: SampleChoice {
        choice(of: 0, keeping: .card(size))
    }

    public func sizes(of sample: Int) -> [SampleSize] {
        guard all.indices.contains(sample), !all[sample].sizes.isEmpty else { return [.card(size)] }
        return all[sample].sizes
    }

    public func face(of sample: Int) -> ViewTree {
        all.indices.contains(sample) ? all[sample].frame.face : face
    }

    func choice(of sample: Int, keeping size: SampleSize) -> SampleChoice {
        let sizes = sizes(of: sample)
        return SampleChoice(sample: sample, size: sizes.contains(size) ? size : sizes[0])
    }

    static func read(of spot: Spot, count: Int = .max) -> SpotSamples {
        SpotSamples(SpotSample.read(in: spot.folder, kinds: spot.kinds, count: count), spot: spot)
    }
}
