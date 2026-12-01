import Foundation

public struct AccountRecord: Equatable, Sendable {
    private static let wordsPrefix = "nip06 "
    private static let backedUpLine = "backed-up"
    private static let unclaimedLine = "unclaimed"
    private static let handlePrefix = "handle "
    private static let sincePrefix = "since "
    private static let keyPrefix = "key "
    private static let eventPrefix = "event "

    public let key: AccountKey
    public let account: String?
    public var isBackedUp: Bool
    public private(set) var handle: String?
    public private(set) var isUnclaimed: Bool
    public let since: String?
    public let history: [NostrEvent]

    public init(key: AccountKey, isBackedUp: Bool = false, handle: String? = nil, isUnclaimed: Bool = false, since: String? = nil, history: [NostrEvent] = []) {
        self.key = key
        account = key.account
        self.isBackedUp = isBackedUp
        self.handle = handle.flatMap { $0.isEmpty ? nil : $0 }
        self.isUnclaimed = isUnclaimed && self.handle != nil
        self.since = since
        self.history = history
    }

    init?(lines: [String]) throws {
        guard let first = lines.first else { return nil }
        let rest = lines.dropFirst()
        func value(_ prefix: String) -> String? {
            rest.first { $0.hasPrefix(prefix) }.map { String($0.dropFirst(prefix.count)) }
        }
        let key: AccountKey
        if first.hasPrefix("nsec") {
            key = try AccountKey(nsec: first)
        } else if first.hasPrefix(Self.wordsPrefix) {
            key = try AccountKey(words: first.dropFirst(Self.wordsPrefix.count).split(separator: " ").map(String.init), index: value(Self.keyPrefix).flatMap(Int.init) ?? 0)
        } else {
            return nil
        }
        let history = rest.filter { $0.hasPrefix(Self.eventPrefix) }.compactMap { try? NostrEvent(line: String($0.dropFirst(Self.eventPrefix.count))) }
        self.init(
            key: key, isBackedUp: rest.contains(Self.backedUpLine), handle: value(Self.handlePrefix), isUnclaimed: rest.contains(Self.unclaimedLine),
            since: value(Self.sincePrefix), history: history
        )
    }

    public func chain(known chains: KnownChains? = nil) throws -> AccountChain {
        guard let words = key.words else { throw SpotError.fault("Sign in with your 12 words to share, since a key alone cannot start an account.") }
        let own = history.isEmpty ? nil : try? AccountChain(events: history)
        for chain in [own, account.flatMap { chains?.read($0) }].compactMap(\.self) where chain.id == account && chain.keys.indices.contains(key.index) && chain.keys[key.index] == key.publicKey {
            return try chain.through(key.index)
        }
        return try AccountChain.derive(from: words, through: key.index)
    }

    func named(_ handle: String?) -> AccountRecord {
        var named = self
        named.handle = handle
        named.isUnclaimed = named.isUnclaimed && handle != nil
        return named
    }

    func claimed(_ isClaimed: Bool) -> AccountRecord {
        var claimed = self
        claimed.isUnclaimed = !isClaimed && handle != nil
        return claimed
    }

    static func day(of date: Date) -> String {
        date.formatted(.iso8601.year().month().day().dateSeparator(.dash))
    }

    var lines: [String] {
        [key.words.map { Self.wordsPrefix + $0.joined(separator: " ") } ?? key.nsec]
            + (key.index > 0 ? [Self.keyPrefix + String(key.index)] : [])
            + (isBackedUp ? [Self.backedUpLine] : [])
            + (handle.map { [Self.handlePrefix + $0] } ?? [])
            + (isUnclaimed ? [Self.unclaimedLine] : [])
            + (since.map { [Self.sincePrefix + $0] } ?? [])
            + history.map { Self.eventPrefix + $0.line }
    }
}
