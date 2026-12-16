import Foundation

public struct Author: Equatable, Sendable {
    public let account: String
    public let handle: String?
    public let chop: Chop
    public var isConfirmed = false
    public let versions: [Int]
    public let isForkSource: Bool
    public let shortKey: String?
    private let publicKey: String?

    public init(account: String, handle: String?, chop: Chop, isConfirmed: Bool = false, versions: [Int] = [], isForkSource: Bool = false, publicKey: String? = nil) {
        self.account = account
        self.handle = handle
        self.chop = chop
        self.isConfirmed = isConfirmed
        self.versions = versions
        self.isForkSource = isForkSource
        self.publicKey = publicKey
        shortKey = publicKey.map { AccountKey.short(AccountKey.npub(of: $0)) }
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
        Author(account: account, handle: handle, chop: chop, isConfirmed: isConfirmed, versions: versions, isForkSource: isForkSource, publicKey: publicKey)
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

    func stamp(of owner: AccountStatus?) -> [(String, String)] {
        let name = [("account", account), ("title", shown ?? "Unnamed")]
        guard let owner, owner.id == account, let key = owner.shortNpub else { return name + [("detail", confirmedMark ?? suffix)] + chop.fields }
        let facts = [("mark", confirmedMark), ("since", owner.sinceLine)].compactMap { key, value in value.map { (key, $0) } }
        return name + [("detail", key)] + facts + chop.fields
    }

    private var shown: String? {
        handle.map { "@\(AccountHandle($0)?.name ?? $0)" }
    }
}
