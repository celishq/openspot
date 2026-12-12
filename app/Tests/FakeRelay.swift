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
                return event.publicKey == key || StoreVerdict.newest(of: event.id, in: labels).flatMap(StoreVerdict.init(label:)) == .approved
            default:
                return StoreVerdict(label: event) != .rejected || event.value(of: "e").flatMap(author) == key
            }
        }
    }
}
