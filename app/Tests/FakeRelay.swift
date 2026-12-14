import Foundation
import Synchronization
@testable import OpenspotCore

final class FakeRelay: Relay {
    private let kept = Mutex<[NostrEvent]>([])
    private let admins: Set<String>
    private let isDown = Mutex(false)
    private let asked = Mutex(0)

    var asks: Int {
        asked.withLock { $0 }
    }

    init(admins: [String] = []) {
        self.admins = Set(admins)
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
                guard (try? StoreRelease(event: event)) != nil else { throw StoreFault.rejected(host: "relay.test", message: "invalid: the proof does not hold") }
            case StoreVerdict.kind where StoreRemoval(label: event) != nil:
                try admit(removal: event, over: events)
            case StoreVerdict.kind:
                guard admins.contains(event.publicKey) else { throw StoreFault.rejected(host: "relay.test", message: "restricted: only an admin approves or rejects a release") }
                guard let verdict = StoreVerdict(label: event) else { throw StoreFault.rejected(host: "relay.test", message: "invalid: a 1985 carries the label approved or rejected") }
                guard verdict == .approved || !event.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    throw StoreFault.rejected(host: "relay.test", message: "invalid: a rejection carries its reason in its content")
                }
                guard events.contains(where: { $0.id == event.value(of: "e") && $0.kind == StoreRelease.kind }) else {
                    throw StoreFault.rejected(host: "relay.test", message: "invalid: the e tag names no stored release")
                }
            default:
                throw StoreFault.rejected(host: "relay.test", message: "restricted: this relay takes kinds 1063 and 1985 only")
            }
            if !events.contains(where: { $0.id == event.id }) { events.append(event) }
        }
    }

    private func admit(removal event: NostrEvent, over events: [NostrEvent]) throws {
        let refuse = { (message: String) in StoreFault.rejected(host: "relay.test", message: message) }
        guard let removal = StoreRemoval(label: event), let listing = Self.listing(of: removal, in: events) else {
            throw refuse("invalid: the relay holds no release of this spot by this account")
        }
        guard removal.version == listing.last.version else { throw refuse("invalid: version is not \(listing.last.version), the newest release of this spot by this account") }
        guard event.publicKey != listing.proof.owner.current else { return }
        guard admins.contains(event.publicKey) else { throw refuse("restricted: only the owner of the spot or an admin removes it") }
        guard !event.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw refuse("invalid: an admin's removal carries its reason in its content") }
    }

    private static func listing(of removal: StoreRemoval, in events: [NostrEvent]) -> StoreRelease? {
        events.compactMap { try? StoreRelease(event: $0) }.filter { $0.last.spot == removal.spot && $0.proof.owner.id == removal.account }.max { $0.last.version < $1.last.version }
    }

    func events(_ filter: RelayFilter, signedIn: RelaySignIn?) async throws -> [NostrEvent] {
        asked.withLock { $0 += 1 }
        if isDown.withLock({ $0 }) { throw StoreFault.unreachable("Openspot can't reach relay.test.") }
        var key: String?
        if let signedIn {
            let event = try signedIn.event(answering: "challenge", of: URL(fileURLWithPath: "/"))
            guard event.isAuthentic, event.value(of: "challenge") == "challenge" else { throw StoreFault.refused("relay.test refused your sign-in: invalid") }
            key = event.publicKey
        }
        let isAdmin = key.map(admins.contains) ?? false
        let all = kept.withLock { $0 }
        let labels = all.filter { $0.kind == StoreVerdict.kind }
        let author = { (release: String) in all.first { $0.id == release }?.publicKey }
        return all.filter { event in
            guard filter.matches(event), !isAdmin else { return isAdmin && filter.matches(event) }
            switch event.kind {
            case StoreRelease.kind:
                let isListed = StoreVerdict.newest(of: event.id, in: labels).flatMap(StoreVerdict.init(label:)) == .approved
                return event.publicKey == key || isListed && (try? StoreRelease(event: event)).flatMap { StoreRemoval.taking($0, in: labels) } == nil
            case _ where StoreRemoval(label: event) != nil:
                return StoreRemoval(label: event).flatMap { Self.listing(of: $0, in: all) }?.proof.owner.current == key
            default:
                return StoreVerdict(label: event) != .rejected || event.value(of: "e").flatMap(author) == key
            }
        }
    }
}
