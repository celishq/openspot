import Foundation

public struct SampleForms: Identifiable, Equatable, Sendable {
    public let sample: SpotSample
    public let rows: [[SpotSize]]
    public let hasSheet: Bool

    init(_ sample: SpotSample) {
        self.sample = sample
        let cards = SpotSize.all.filter(sample.frame.face.draws)
        rows = [[SpotSize.small, .wide, .square], [.strip], [.large]].map { $0.filter(cards.contains) }.filter { !$0.isEmpty }
        hasSheet = !sample.frame.items.isEmpty || !SheetParts(output: sample.frame).parts.isEmpty
    }

    public var id: String {
        sample.id
    }

    public var isEmpty: Bool {
        rows.isEmpty && !hasSheet
    }
}
