import Foundation

public struct SampleForms: Identifiable, Equatable, Sendable {
    public let sample: SpotSample
    public let cards: [SpotSize]
    public let hasSheet: Bool

    init(_ sample: SpotSample) {
        self.sample = sample
        cards = SpotSize.all.filter(sample.frame.face.draws)
        hasSheet = !sample.frame.items.isEmpty || !SheetParts(output: sample.frame).parts.isEmpty
    }

    public var id: String {
        sample.id
    }

    public var isEmpty: Bool {
        cards.isEmpty && !hasSheet
    }
}
