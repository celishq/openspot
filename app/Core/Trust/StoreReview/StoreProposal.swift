import Foundation

public struct StoreProposal: Equatable, Sendable {
    public let event: String
    public let file: URL

    public static func isEvent(_ text: String) -> Bool {
        text.count == 64 && text.allSatisfy { $0.isHexDigit && !$0.isUppercase }
    }
}
