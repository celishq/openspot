import Foundation

public struct SpotPage: Identifiable, Equatable, Sendable {
    public let id: String
    public let spot: Spot
    public let readme: Readme
    public let shown: [MarkdownBlock]
    public let trust: [ReviewLine]
    public let canDo: SpotCanDo?
    private let level: SpotLevel?
    private let sentence: String?
    public let copy: SpotCopy
    public let samples: SpotSamples
    public let history: SignedHistory
    public let facts: PageFacts
    public let isCard: Bool

    init(id: String, spot: Spot, review: ReviewSpot?, copy: SpotCopy, history: SignedHistory, revision: SpotRevision?, drawsViews: Bool = false, isCard: Bool = false, now: Date) {
        let readme = Readme(Readme.read(at: Readme.url(beside: spot.url)), in: spot.folder)
        self.id = id
        self.spot = spot
        self.readme = readme
        shown = readme.blocks(under: spot.name)
        trust = review?.lines ?? []
        canDo = review?.canDo
        level = review?.level
        sentence = review?.sentence
        self.copy = copy
        samples = SpotSamples.read(of: spot, drawsViews: drawsViews)
        self.history = history
        facts = PageFacts(version: history.version, date: revision?.day(now: now), bytes: review?.shared.files.map { Int64($0.contents.count) } ?? [])
        self.isCard = isCard
    }

    public var isCore: Bool {
        copy == .core
    }

    public var author: String {
        isCore ? AppSetting.name : history.author
    }

    public var origin: String {
        isCore ? "Comes with the app" : ""
    }

    public var signer: String? {
        history.authors.first?.name
    }

    public var summary: String? {
        for block in shown {
            guard case .text(let paragraphs) = block, let paragraph = paragraphs.first(where: { $0.level == nil }) else { continue }
            return String(paragraph.text.characters)
        }
        return spot.subtitle
    }

    public var warning: Remark? {
        guard copy == .missing else { return nil }
        if level == .sharesYourData, let sentence { return Remark(sentence, symbol: SpotLevel.sharesYourData.symbol, tone: .warn) }
        guard spot.uses.contains(.fullAccess) else { return nil }
        let trust = signer.map { "Install it only if you trust \($0)." } ?? "No one signed it, so install it only if you trust where it came from."
        return Remark(
            "\(spot.name) runs outside the sandbox. It can read and change your files, reach the network and control your other apps, with each permission you gave Openspot. \(trust)",
            symbol: "exclamationmark.shield.fill", tone: .warn
        )
    }
}
