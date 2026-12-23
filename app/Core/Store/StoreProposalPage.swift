import Foundation

public struct StoreProposalPage: Equatable, Sendable {
    public let event: String
    public let item: String
    let source: StoreSource
    var verdict: StoreVerdict?

    static func isEvent(_ text: String) -> Bool {
        text.count == 64 && text.allSatisfy { $0.isHexDigit && !$0.isUppercase }
    }
}
