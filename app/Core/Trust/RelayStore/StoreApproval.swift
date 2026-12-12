import Foundation

enum StoreApproval {
    static let kind = 1985
    static let namespace = "sh.openspot.store"
    static let approved = "approved"

    static func sign(_ release: StoreRelease, by key: AccountKey, at date: Date = Date()) throws -> NostrEvent {
        try NostrEvent.sign(kind: kind, tags: [["L", namespace], ["l", approved, namespace], ["e", release.id], ["p", release.event.publicKey]], content: "", by: key, at: date)
    }

    static func approves(_ event: NostrEvent) -> Bool {
        event.kind == kind && event.tags.contains(["L", namespace]) && event.tags.contains(["l", approved, namespace])
    }
}
