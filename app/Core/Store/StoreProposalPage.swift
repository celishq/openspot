import Foundation

public struct StoreProposalPage: Equatable, Sendable {
    public let event: String
    public let item: String
    let source: StoreSource
    var verdict: StoreVerdict?
}
