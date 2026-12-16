import Foundation

enum StoreLabel: Sendable {
    case verdict(StoreVerdict, release: String)
    case removal(SpotListing, version: Int)

    static let kind = 1985
    static let namespace = "sh.openspot.store"
    private static let removed = "removed"

    init?(_ event: NostrEvent) {
        guard event.kind == Self.kind, event.tags.contains(["L", Self.namespace]) else { return nil }
        if event.tags.contains(["l", Self.removed, Self.namespace]) {
            guard let spot = event.value(of: "i"), let account = event.value(of: "o"), let version = event.value(of: "version").flatMap(Int.init), version > 0 else { return nil }
            self = .removal(SpotListing(spot: spot, account: account), version: version)
        } else if let verdict = [StoreVerdict.approved, .rejected].first(where: { event.tags.contains(["l", $0.rawValue, Self.namespace]) }), let release = event.value(of: "e") {
            self = .verdict(verdict, release: release)
        } else {
            return nil
        }
    }

    static func sign(_ verdict: StoreVerdict, on release: StoreRelease, reason: String, by key: AccountKey, at date: Date) throws -> NostrEvent {
        try sign(verdict.rawValue, [["e", release.id], ["p", release.event.publicKey]], reason: reason, by: key, at: date)
    }

    static func removal(of release: StoreRelease, reason: String, by key: AccountKey, at date: Date) throws -> NostrEvent {
        let listing = SpotListing(release)
        return try sign(removed, [["i", listing.spot], ["o", listing.account], ["version", String(release.last.version)]], reason: reason, by: key, at: date)
    }

    private static func sign(_ word: String, _ tags: [[String]], reason: String, by key: AccountKey, at date: Date) throws -> NostrEvent {
        try NostrEvent.sign(kind: kind, tags: [["L", namespace], ["l", word, namespace]] + tags, content: reason, by: key, at: date)
    }
}
