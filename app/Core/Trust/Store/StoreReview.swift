import Foundation

public struct StoreReview: Equatable, Sendable {
    public let name: String
    public let from: String
    public let updated: String?
    public let lines: [ReviewLine]
    let install: SpotInstall
    let clashes: Bool
}
