import Foundation
import Synchronization
@testable import OpenspotCore

final class FakeInbox: Sendable {
    private let gifts = Mutex<[NostrEvent]>([])
    private let refusal = Mutex<String?>(nil)
    private let relay = Mutex<LocalRelay?>(nil)

    init() throws {
        let made = try LocalRelay(greeting: ["[\"AUTH\",\"challenge\"]"]) { [weak self] in self?.answers(to: $0) ?? [] }
        relay.withLock { $0 = made }
    }

    var server: String? {
        relay.withLock { $0?.url }.map { $0.absoluteString.replacingOccurrences(of: "ws://", with: "http://") }
    }

    func stop() {
        relay.withLock { $0?.stop() }
    }

    func refuse(_ words: String) {
        refusal.withLock { $0 = words }
    }

    func bring(_ text: String, from sender: AccountKey, to channel: Channel, expires: Date) throws -> NostrEvent {
        let gift = try Gift(text, tags: [["subject", "Sign in"]], from: sender, to: channel.key.publicKey, expiration: expires).event
        gifts.withLock { $0.append(gift) }
        return gift
    }

    func heard(kind: Int) -> [NostrEvent] {
        (relay.withLock { $0?.heard } ?? []).filter { $0.hasPrefix("[\"EVENT\",") }.compactMap { try? NostrEvent(line: String($0.dropFirst(9).dropLast())) }.filter { $0.kind == kind }
    }

    private func answers(to text: String) -> [String] {
        guard let frame = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [Any], let name = frame.first as? String else { return [] }
        if name == "REQ" { return gifts.withLock { $0.map { "[\"EVENT\",\"gifts\",\($0.line)]" } } + ["[\"EOSE\",\"gifts\"]"] }
        guard let event = frame.last as? [String: Any], let id = event["id"] as? String else { return [] }
        if event["kind"] as? Int == Gift.kind, let words = refusal.withLock({ $0 }) { return ["[\"OK\",\"\(id)\",false,\"\(words)\"]"] }
        return ["[\"OK\",\"\(id)\",true,\"\"]"]
    }
}
