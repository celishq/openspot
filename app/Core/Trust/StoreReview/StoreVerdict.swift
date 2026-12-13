import Foundation

enum StoreVerdict: String, Sendable {
    case approved
    case rejected

    static let kind = 1985
    static let namespace = "sh.openspot.store"

    init?(label event: NostrEvent) {
        guard event.kind == Self.kind, event.tags.contains(["L", Self.namespace]) else { return nil }
        guard let found = [Self.approved, .rejected].first(where: { event.tags.contains(["l", $0.rawValue, Self.namespace]) }) else { return nil }
        self = found
    }

    static func newest(of release: String, in labels: [NostrEvent]) -> NostrEvent? {
        labels.filter { $0.value(of: "e") == release && StoreVerdict(label: $0) != nil }.max { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }
    }

    func sign(_ release: StoreRelease, reason: String = "", by key: AccountKey, at date: Date) throws -> NostrEvent {
        let tags = [["L", Self.namespace], ["l", rawValue, Self.namespace], ["e", release.id], ["p", release.event.publicKey]]
        return try NostrEvent.sign(kind: Self.kind, tags: tags, content: reason, by: key, at: date)
    }
}
