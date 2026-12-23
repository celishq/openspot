import Foundation
import Network
import Synchronization
@testable import OpenspotCore

final class FakeInbox: Sendable {
    private let gifts = Mutex<[NostrEvent]>([])
    private let refusal = Mutex<String?>(nil)
    private let relay = Mutex<LocalRelay?>(nil)
    private let isSilent = Mutex(false)
    private let earlier = Mutex<[String]>([])

    init() throws {
        try listen(on: .any)
    }

    private func listen(on port: NWEndpoint.Port) throws {
        let made = try LocalRelay(greeting: ["[\"AUTH\",\"challenge\"]"], port: port) { [weak self] in self?.answers(to: $0) ?? [] }
        relay.withLock { $0 = made }
    }

    var server: String? {
        relay.withLock { $0?.url }.map { $0.absoluteString.replacingOccurrences(of: "ws://", with: "http://") }
    }

    func stop() {
        relay.withLock { $0?.stop() }
    }

    func start() throws {
        guard let old = relay.withLock({ $0 }), let port = old.url?.port.flatMap({ NWEndpoint.Port(rawValue: UInt16($0)) }) else { return }
        earlier.withLock { $0 += old.heard }
        try listen(on: port)
    }

    var opened: Int {
        relay.withLock { $0?.opened ?? 0 }
    }

    func pings() -> Int {
        relay.withLock { $0?.heard.count { $0 == "ping" } ?? 0 }
    }

    func goSilent(_ silent: Bool) {
        isSilent.withLock { $0 = silent }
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
        (earlier.withLock { $0 } + (relay.withLock { $0?.heard } ?? [])).filter { $0.hasPrefix("[\"EVENT\",") }.compactMap { try? NostrEvent(line: String($0.dropFirst(9).dropLast())) }.filter { $0.kind == kind }
    }

    private func answers(to text: String) -> [String] {
        if text == "ping" { return isSilent.withLock { $0 } ? [] : ["pong"] }
        guard let frame = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [Any], let name = frame.first as? String else { return [] }
        if name == "REQ" { return gifts.withLock { $0.map { "[\"EVENT\",\"gifts\",\($0.line)]" } } + ["[\"EOSE\",\"gifts\"]"] }
        guard let event = frame.last as? [String: Any], let id = event["id"] as? String else { return [] }
        if event["kind"] as? Int == Gift.kind, let words = refusal.withLock({ $0 }) { return ["[\"OK\",\"\(id)\",false,\"\(words)\"]"] }
        return ["[\"OK\",\"\(id)\",true,\"\"]"]
    }
}
