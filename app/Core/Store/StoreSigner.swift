import Foundation

public struct StoreSigner: Equatable, Sendable {
    public let npub: String
    public let handle: String?
    public let chop: Chop

    public var short: String {
        AccountKey.short(npub)
    }
}
