import Foundation

public struct SpotSamples: Equatable, Sendable {
    public let all: [SpotSample]
    public let face: ViewTree
    public let size: SpotSize
    public let drawsCard: Bool
    public let card: SampleCard
    private let hidden: Set<String>

    init(_ all: [SpotSample], spot: Spot, drawsViews: Bool = true) {
        let hidden = drawsViews ? [] : Set(all.filter { sample in SpotSize.all.contains(where: sample.frame.face.drawsView) }.map(\.id))
        let drawn = all.first?.frame.face ?? .empty
        let face = all.first.map { hidden.contains($0.id) } == true ? ViewTree.empty : drawn
        let size = ([spot.size] + SpotSize.all).first(where: drawn.draws) ?? .strip
        let header = SpotState(title: spot.name, subtitle: spot.subtitle, face: face)
        self.all = all
        self.hidden = hidden
        self.face = face
        self.size = size
        drawsCard = SpotSize.all.contains(where: drawn.draws)
        card = SampleCard(size: drawsCard ? size : spot.size, state: all.first.map { SpotState(output: $0.frame, header: header).with(face: face) } ?? header)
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

    public func hidesView(of id: String) -> Bool {
        hidden.contains(id)
    }

    public func face(of id: String) -> ViewTree {
        hidesView(of: id) ? .empty : sample(id)?.frame.face ?? face
    }

    public func card(of id: String, for spot: Spot) -> SpotState {
        let header = SpotState(title: spot.name, subtitle: spot.subtitle)
        return sample(id).map { SpotState(output: $0.frame, header: header).with(face: face(of: id)) } ?? SpotState(title: spot.name, subtitle: spot.subtitle, face: face)
    }

    public func choice(after shown: SampleChoice?, size: SampleSize) -> SampleChoice? {
        shown.flatMap { sample($0.sample) }.map { choice(of: $0, keeping: size) } ?? shown
    }

    public func choice(after shown: SampleChoice?, sample id: String) -> SampleChoice? {
        sample(id).map { choice(of: $0, keeping: shown?.size ?? .card(size)) } ?? shown
    }

    private func choice(of sample: SpotSample, keeping size: SampleSize) -> SampleChoice {
        SampleChoice(sample: sample.id, size: sample.sizes.contains(size) ? size : sample.sizes.first ?? .card(self.size))
    }

    func kept(_ choice: SampleChoice?) -> SampleChoice? {
        choice.flatMap { choice in sample(choice.sample).map { self.choice(of: $0, keeping: choice.size) } } ?? first
    }

    static func read(of spot: Spot, count: Int = .max, drawsViews: Bool = true) -> SpotSamples {
        SpotSamples(SpotSample.read(in: spot.folder, kinds: spot.kinds, count: count), spot: spot, drawsViews: drawsViews)
    }
}
