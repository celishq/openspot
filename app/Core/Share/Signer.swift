import Foundation

public struct Signer: Equatable, Sendable {
    public let account: String
    public let handle: String?
    public let chop: Chop
    public var isConfirmed = false

    public var short: String {
        isConfirmed ? "✓ openspot.sh" : AccountChain.suffix(of: account)
    }
}
