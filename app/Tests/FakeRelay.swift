import Foundation
import Synchronization
@testable import OpenspotCore

final class FakeRelay: Relay {
    private let kept = Mutex<[NostrEvent]>([])
    private let admins: Set<String>
    private let isDown = Mutex(false)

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
            case StoreApproval.kind:
                guard admins.contains(event.publicKey) else { throw StoreFault.rejected(host: "relay.test", message: "restricted: only an admin approves a release") }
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
        if isDown.withLock({ $0 }) { throw StoreFault.unreachable("Openspot can't reach relay.test.") }
        var key: String?
        if let signedIn {
            let event = try signedIn.event(answering: "challenge", of: URL(fileURLWithPath: "/"))
            guard event.isAuthentic, event.value(of: "challenge") == "challenge" else { throw StoreFault.refused("relay.test refused your sign-in: invalid") }
            key = event.publicKey
        }
        let isAdmin = key.map(admins.contains) ?? false
        let all = kept.withLock { $0 }
        let approved = Set(all.filter { $0.kind == StoreApproval.kind }.compactMap { $0.value(of: "e") })
        return all.filter { filter.matches($0) && (isAdmin || $0.kind != StoreRelease.kind || approved.contains($0.id)) }
    }
}
