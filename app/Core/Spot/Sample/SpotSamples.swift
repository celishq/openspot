import Foundation

public struct SpotSamples: Equatable, Sendable {
    public let all: [SpotSample]
    public let face: ViewTree
    public let size: SpotSize
    public let drawsCard: Bool
    public let card: SampleCard

    init(_ all: [SpotSample], spot: Spot) {
        self.all = all
        face = all.first?.frame.face ?? .empty
        size = ([spot.size] + SpotSize.all).first(where: face.draws) ?? .strip
        drawsCard = SpotSize.all.contains(where: face.draws)
        let header = SpotState(title: spot.name, subtitle: spot.subtitle, face: face)
        card = SampleCard(size: drawsCard ? size : spot.size, state: all.first.map { SpotState(output: $0.frame, header: header) } ?? header)
    }

    public var first: SampleChoice? {
        all.first.map { choice(of: $0, keeping: .card(size)) }
    }

    public func sample(_ id: String) -> SpotSample? {
        all.first { $0.id == id }
    }

    public func sizes(of id: String) -> [SampleSize] {
        sample(id)?.sizes ?? []
    }

    public func face(of id: String) -> ViewTree {
        sample(id)?.frame.face ?? face
    }

    public func card(of id: String, for spot: Spot) -> SpotState {
        let header = SpotState(title: spot.name, subtitle: spot.subtitle)
        return sample(id).map { SpotState(output: $0.frame, header: header) } ?? SpotState(title: spot.name, subtitle: spot.subtitle, face: face)
    }

    func choice(of sample: SpotSample, keeping size: SampleSize) -> SampleChoice {
        SampleChoice(sample: sample.id, size: sample.sizes.contains(size) ? size : sample.sizes.first ?? .card(self.size))
    }

    func kept(_ choice: SampleChoice?) -> SampleChoice? {
        choice.flatMap { choice in sample(choice.sample).map { self.choice(of: $0, keeping: choice.size) } } ?? first
    }

    static func read(of spot: Spot, count: Int = .max) -> SpotSamples {
        SpotSamples(SpotSample.read(in: spot.folder, kinds: spot.kinds, count: count), spot: spot)
    }
}
