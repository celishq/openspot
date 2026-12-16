import Foundation

public struct Author: Equatable, Sendable {
    public let account: String
    public let handle: String?
    public private(set) var chop: Chop
    public var isConfirmed = false
    public let versions: [Int]
    public let isForkSource: Bool
    public private(set) var shortKey: String?
    private var since: String?

    public init(account: String, handle: String?, chop: Chop, isConfirmed: Bool = false, versions: [Int] = [], isForkSource: Bool = false, shortKey: String? = nil, since: String? = nil) {
        self.account = account
        self.handle = handle
        self.chop = chop
        self.isConfirmed = isConfirmed
        self.versions = versions
        self.isForkSource = isForkSource
        self.shortKey = shortKey
        self.since = since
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
        var author = self
        author.chop = chop
        author.isConfirmed = isConfirmed
        return author
    }

    func known(to owner: AccountStatus?) -> Author {
        guard let owner, owner.id == account else { return self }
        var author = self
        author.shortKey = owner.shortNpub
        author.since = owner.sinceLine
        return author
    }

    public var suffix: String {
        AccountChain.suffix(of: account)
    }

    public var name: String {
        guard let shown else { return suffix }
        return isConfirmed ? shown : "\(shown)·\(suffix)"
    }

    public var confirmedMark: String? {
        guard isConfirmed, let domain = handle.flatMap({ AccountHandle($0) })?.domain else { return nil }
        return "✓ \(domain)"
    }

    var stamp: [(String, String)] {
        let facts = [("mark", shortKey == nil ? nil : confirmedMark), ("since", since)].compactMap { key, value in value.map { (key, $0) } }
        return [("account", account), ("title", shown ?? "Unnamed"), ("detail", shortKey ?? confirmedMark ?? suffix)] + facts + chop.fields
    }

    private var shown: String? {
        handle.map { "@\(AccountHandle($0)?.name ?? $0)" }
    }
}
