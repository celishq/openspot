import Foundation

public struct Author: Equatable, Sendable {
    public static let confirmedMark = "✓ openspot.sh"

    public let account: String
    public let handle: String?
    public let chop: Chop
    public var isConfirmed = false

    public init(account: String, handle: String?, chop: Chop, isConfirmed: Bool = false) {
        self.account = account
        self.handle = handle
        self.chop = chop
        self.isConfirmed = isConfirmed
    }

    public var suffix: String {
        AccountChain.suffix(of: account)
    }

    public var name: String {
        guard let handle else { return suffix }
        return isConfirmed ? "@\(handle)" : "@\(handle)·\(suffix)"
    }

    var stamp: [(String, String)] {
        [("account", account), ("title", handle.map { "@\($0)" } ?? "Unnamed"), ("detail", isConfirmed ? Self.confirmedMark : suffix)] + chop.fields
    }
}
