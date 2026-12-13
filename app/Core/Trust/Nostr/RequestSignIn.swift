import CryptoKit
import Foundation

public struct RequestSignIn: Sendable {
    static let kind = 27235
    static let scheme = "Nostr"

    let key: AccountKey

    func event(of url: URL, method: String, body: Data?, at date: Date = Date()) throws -> NostrEvent {
        let payload = body.flatMap { $0.isEmpty ? nil : [["payload", Data(SHA256.hash(data: $0)).hex]] } ?? []
        return try NostrEvent.sign(kind: Self.kind, tags: [["u", url.absoluteString], ["method", method.uppercased()]] + payload, content: "", by: key, at: date)
    }

    func header(of url: URL, method: String, body: Data?, at date: Date = Date()) throws -> String {
        "\(Self.scheme) " + Data(try event(of: url, method: method, body: body, at: date).line.utf8).base64EncodedString()
    }
}
