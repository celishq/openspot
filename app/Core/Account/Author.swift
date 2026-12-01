import Foundation

public struct Author: Equatable, Sendable {
    public static let confirmedMark = "✓ openspot.sh"

    public let account: String
    public let handle: String?
    public let chop: Chop
    public var isConfirmed = false
    public let versions: [Int]
    public let isForkSource: Bool

    public init(account: String, handle: String?, chop: Chop, isConfirmed: Bool = false, versions: [Int] = [], isForkSource: Bool = false) {
        self.account = account
        self.handle = handle
        self.chop = chop
        self.isConfirmed = isConfirmed
        self.versions = versions
        self.isForkSource = isForkSource
    }

    public var signed: String {
        Self.signed(versions)
    }

    static func signed(_ versions: [Int]) -> String {
        var runs: [ClosedRange<Int>] = []
        for version in versions.sorted() {
            if let last = runs.last, last.upperBound + 1 == version {
                runs[runs.count - 1] = last.lowerBound...version
            } else {
                runs.append(version...version)
            }
        }
        let words = runs.map { $0.count == 1 ? String($0.lowerBound) : "\($0.lowerBound)–\($0.upperBound)" }.joined(separator: ", ")
        return versions.count == 1 ? "Version \(words)" : "Versions \(words)"
    }

    func with(_ chop: Chop, isConfirmed: Bool) -> Author {
        Author(account: account, handle: handle, chop: chop, isConfirmed: isConfirmed, versions: versions, isForkSource: isForkSource)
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
