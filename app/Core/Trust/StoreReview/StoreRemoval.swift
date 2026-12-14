import Foundation

struct StoreRemoval: Sendable {
    static let word = "removed"

    let spot, account, reason: String
    let version: Int

    init?(label event: NostrEvent) {
        let namespace = StoreVerdict.namespace
        guard event.kind == StoreVerdict.kind, event.tags.contains(["L", namespace]), event.tags.contains(["l", Self.word, namespace]) else { return nil }
        guard let spot = event.value(of: "i"), let account = event.value(of: "o"), let version = event.value(of: "version").flatMap(Int.init), version > 0 else { return nil }
        self.spot = spot
        self.account = account
        self.version = version
        reason = event.content
    }

    static func sign(_ release: StoreRelease, reason: String, by key: AccountKey, at date: Date) throws -> NostrEvent {
        let namespace = StoreVerdict.namespace
        let tags = [["L", namespace], ["l", word, namespace], ["i", release.last.spot], ["o", release.proof.owner.id], ["version", String(release.last.version)]]
        return try NostrEvent.sign(kind: StoreVerdict.kind, tags: tags, content: reason, by: key, at: date)
    }

    static func taking(_ release: StoreRelease, in labels: [NostrEvent]) -> StoreRemoval? {
        labels.lazy.compactMap(StoreRemoval.init(label:)).first { $0.takes(release) }
    }

    func takes(_ release: StoreRelease) -> Bool {
        release.last.spot == spot && release.proof.owner.id == account && release.last.version <= version
    }
}
