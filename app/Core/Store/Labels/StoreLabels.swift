import Foundation

struct StoreLabels: Sendable {
    private struct Read: Sendable {
        let event: NostrEvent
        let label: StoreLabel
    }

    private let read: [Read]

    init(_ events: [NostrEvent]) {
        read = events.compactMap { event in StoreLabel(event).map { Read(event: event, label: $0) } }
    }

    var judged: Set<String> {
        Set(read.compactMap { if case .verdict(_, let release) = $0.label { release } else { nil } })
    }

    func hasVerdict(by key: String) -> Bool {
        read.contains { each in
            guard case .verdict = each.label else { return false }
            return each.event.publicKey == key
        }
    }

    func newestVerdict(of release: String) -> (event: NostrEvent, verdict: StoreVerdict)? {
        read.compactMap { each -> (event: NostrEvent, verdict: StoreVerdict)? in
            guard case .verdict(let verdict, release) = each.label else { return nil }
            return (each.event, verdict)
        }.max { ($0.event.createdAt, $0.event.id) < ($1.event.createdAt, $1.event.id) }
    }

    func removal(of release: StoreRelease) -> NostrEvent? {
        let listing = SpotListing(release)
        return read.first { each in
            guard case .removal(listing, let version) = each.label else { return false }
            return release.last.version <= version
        }?.event
    }

    func status(of release: StoreRelease) -> ReleaseStatus {
        if let removal = removal(of: release) { return .removed(reason: removal.publicKey == release.proof.owner.current ? nil : removal.content) }
        guard let newest = newestVerdict(of: release.id) else { return .waiting }
        return newest.verdict == .approved ? .approved : .rejected(reason: newest.event.content)
    }
}
