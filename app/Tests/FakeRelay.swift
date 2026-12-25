import Foundation
import Synchronization
@testable import OpenspotCore

final class FakeRelay: Relay {
    private let kept = Mutex<[NostrEvent]>([])
    private let admins: Set<String>
    private let isDown = Mutex(false)
    private let asked = Mutex(0)
    private let hold = Mutex<AsyncStream<Void>?>(nil)

    var asks: Int {
        asked.withLock { $0 }
    }

    init(admins: [String] = []) {
        self.admins = Set(admins)
    }

    func holdAsks() -> AsyncStream<Void>.Continuation {
        let (stream, end) = AsyncStream.makeStream(of: Void.self)
        hold.withLock { $0 = stream }
        return end
    }

    func goDown() {
        isDown.withLock { $0 = true }
    }

    func stored(_ filter: RelayFilter) -> [NostrEvent] {
        kept.withLock { $0.filter(filter.matches) }
    }

    func publish(_ event: NostrEvent) async throws {
        try kept.withLock { events in
            switch event.kind {
            case StoreRelease.kind:
                guard (try? StoreRelease(event: event)) != nil else { throw ServerFault.rejected(host: "relay.test", message: "invalid: the proof does not hold") }
            case StoreLabel.kind:
                try admit(label: event, over: events)
            default:
                throw ServerFault.rejected(host: "relay.test", message: "restricted: this relay takes kinds 1063 and 1985 only")
            }
            if !events.contains(where: { $0.id == event.id }) { events.append(event) }
        }
    }

    func publish(signedIn: RelaySignIn, after filter: RelayFilter, _ event: @escaping @Sendable ([NostrEvent]) throws -> NostrEvent) async throws {
        try await publish(event(events(filter, signedIn: signedIn)))
    }

    private func admit(label event: NostrEvent, over events: [NostrEvent]) throws {
        let refuse = { (message: String) in ServerFault.rejected(host: "relay.test", message: message) }
        let hasReason = !event.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        switch StoreLabel(event) {
        case .removal(let listing, let version)?:
            guard let newest = Self.newest(listing, in: events) else { throw refuse("invalid: the relay holds no release of this spot by this account") }
            guard version == newest.last.version else { throw refuse("invalid: version is not \(newest.last.version), the newest release of this spot by this account") }
            guard event.publicKey != newest.proof.owner.current else { return }
            guard admins.contains(event.publicKey) else { throw refuse("restricted: only the owner of the spot or an admin removes it") }
            guard hasReason else { throw refuse("invalid: an admin's removal carries its reason in its content") }
        case .verdict(let verdict, let release)?:
            guard admins.contains(event.publicKey) else { throw refuse("restricted: only an admin approves or rejects a release") }
            guard verdict == .approved || hasReason else { throw refuse("invalid: a rejection carries its reason in its content") }
            guard events.contains(where: { $0.id == release && $0.kind == StoreRelease.kind }) else { throw refuse("invalid: the e tag names no stored release") }
        case nil:
            guard admins.contains(event.publicKey) else { throw refuse("restricted: only an admin approves or rejects a release") }
            throw refuse("invalid: a 1985 carries the label approved or rejected")
        }
    }

    private static func newest(_ listing: SpotListing, in events: [NostrEvent]) -> StoreRelease? {
        SpotListing.newest(events.compactMap { try? StoreRelease(event: $0) })[listing]
    }

    func events(_ filter: RelayFilter, signedIn: RelaySignIn?) async throws -> [NostrEvent] {
        asked.withLock { $0 += 1 }
        if let held = hold.withLock({ $0 }) { for await _ in held {} }
        if isDown.withLock({ $0 }) { throw ServerFault.unreachable("Openspot can't reach relay.test.") }
        var key: String?
        if let signedIn {
            let event = try signedIn.event(answering: "challenge", of: URL(fileURLWithPath: "/"))
            guard event.isAuthentic, event.value(of: "challenge") == "challenge" else { throw ServerFault.refused("relay.test refused your sign-in: invalid") }
            key = event.publicKey
        }
        let isAdmin = key.map(admins.contains) ?? false
        let all = kept.withLock { $0 }
        let labels = StoreLabels(all.filter { $0.kind == StoreLabel.kind })
        let isOwn = { (release: NostrEvent) in release.publicKey == key || (try? StoreRelease(event: release))?.proof.owner.current == key }
        return all.filter { event in
            guard filter.matches(event), !isAdmin else { return isAdmin && filter.matches(event) }
            switch event.kind {
            case StoreRelease.kind:
                return isOwn(event) || (try? StoreRelease(event: event)).map { labels.status(of: $0) == .approved } == true
            default:
                switch StoreLabel(event) {
                case .removal(let listing, _)?: return Self.newest(listing, in: all)?.proof.owner.current == key
                case .verdict(.rejected, let release)?: return all.first { $0.id == release }.map(isOwn) ?? false
                default: return true
                }
            }
        }
    }
}
