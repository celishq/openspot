import Foundation

public struct StoreReview: Equatable, Sendable {
    public let name: String
    public let from: String
    public let updated: String?
    public let lines: [ReviewLine]
    public let author: String?
    public let warnings: [ReviewSentence]
    public let isRisky: Bool
    let install: SpotInstall
    let clashes: Bool
    public let isByAnother: Bool

    public var id: String {
        install.id
    }

    var isAsked: Bool {
        author == nil || !warnings.isEmpty
    }

    func isSame(as other: StoreReview) -> Bool {
        install == other.install && author == other.author && lines == other.lines && warnings == other.warnings
    }
}
