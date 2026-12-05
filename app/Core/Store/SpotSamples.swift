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

    public var first: SampleChoice {
        choice(of: 0, keeping: .card(size))
    }

    public func forms(of sample: Int) -> [SampleForm] {
        guard forms.indices.contains(sample), !forms[sample].isEmpty else { return [.card(size)] }
        return forms[sample].cards.map(SampleForm.card) + (forms[sample].hasSheet ? [.sheet] : [])
    }

    public func face(of sample: Int) -> ViewTree {
        forms.indices.contains(sample) ? forms[sample].sample.frame.face : face
    }

    func choice(of sample: Int, keeping form: SampleForm) -> SampleChoice {
        let all = forms(of: sample)
        return SampleChoice(sample: sample, form: all.contains(form) ? form : all[0])
    }

    static func read(of spot: Spot, count: Int = .max) -> SpotSamples {
        SpotSamples(SpotSample.read(in: spot.folder, kinds: spot.kinds, count: count), spot: spot)
    }
}
