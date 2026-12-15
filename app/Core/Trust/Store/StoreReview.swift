import Foundation

public struct StoreReview: Equatable, Sendable {
    public let name: String
    public let from: String
    public let updated: String?
    public let lines: [ReviewLine]
    public let author: String?
    public let warnings: [String]
    public let isRisky: Bool
    let install: SpotInstall
    let clashes: Bool

    public var id: String {
        install.id
    }

    func isSame(as other: StoreReview) -> Bool {
        install == other.install && lines == other.lines && warnings == other.warnings
    }
}
