import CryptoKit
import Foundation

struct RequestSignature: Sendable {
    static let kind = 27235
    static let scheme = "Nostr"

    static let accountTag = "account"

    let key: AccountKey
    let account: AccountChain?

    init(key: AccountKey, account: AccountChain? = nil) {
        self.key = key
        self.account = account
    }

    init(_ record: AccountRecord, known chains: KnownChains? = nil) {
        self.init(key: record.key, account: try? record.chain(known: chains))
    }

    func event(of url: URL, method: String, body: Data?, at date: Date = Date()) throws -> NostrEvent {
        let payload = body.flatMap { $0.isEmpty ? nil : [["payload", Data(SHA256.hash(data: $0)).hex]] } ?? []
        let owner = account.map { [[Self.accountTag] + $0.events.map(\.line)] } ?? []
        return try NostrEvent.sign(kind: Self.kind, tags: [["u", url.absoluteString], ["method", method.uppercased()], ["nonce", UUID().uuidString]] + payload + owner, content: "", by: key, at: date)
    }

    func header(of url: URL, method: String, body: Data?, at date: Date = Date()) throws -> String {
        "\(Self.scheme) " + Data(try event(of: url, method: method, body: body, at: date).line.utf8).base64EncodedString()
    }
}
