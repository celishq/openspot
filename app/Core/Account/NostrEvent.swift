import CryptoKit
import Foundation

public struct NostrEvent: Equatable, Sendable {
    public let id: String
    public let publicKey: String
    public let createdAt: Int
    public let kind: Int
    public let tags: [[String]]
    public let content: String
    public let signature: String

    public static func sign(kind: Int, tags: [[String]], content: String, by key: AccountKey, at date: Date = Date(), isRepeatable: Bool = false) throws -> NostrEvent {
        let createdAt = Int(date.timeIntervalSince1970)
        let digest = digest(publicKey: key.publicKey, createdAt: createdAt, kind: kind, tags: tags, content: content)
        return NostrEvent(
            id: digest.hex, publicKey: key.publicKey, createdAt: createdAt, kind: kind, tags: tags, content: content,
            signature: try key.sign(digest, isRepeatable: isRepeatable).hex
        )
    }

    public init(line: String) throws {
        try self.init(object: Self.object(of: line))
    }

    init(unsignedLine line: String) throws {
        try self.init(object: Self.object(of: line).merging(["sig": ""]) { $1 })
    }

    init(unsignedKind kind: Int, tags: [[String]], content: String, publicKey: String, at date: Date) {
        let createdAt = Int(date.timeIntervalSince1970)
        let digest = Self.digest(publicKey: publicKey, createdAt: createdAt, kind: kind, tags: tags, content: content)
        self.init(id: digest.hex, publicKey: publicKey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: "")
    }

    private static func object(of line: String) -> [String: Any] {
        (try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any]) ?? [:]
    }

    private init(object: [String: Any]) throws {
        guard let id = object["id"] as? String, let publicKey = object["pubkey"] as? String,
              let createdAt = object["created_at"] as? Int, let kind = object["kind"] as? Int,
              let tags = object["tags"] as? [[String]], let content = object["content"] as? String,
              let signature = object["sig"] as? String
        else { throw SpotError.fault("A line of the proof is not a Nostr event.") }
        self.init(id: id, publicKey: publicKey, createdAt: createdAt, kind: kind, tags: tags, content: content, signature: signature)
    }

    init(id: String, publicKey: String, createdAt: Int, kind: Int, tags: [[String]], content: String, signature: String) {
        self.id = id
        self.publicKey = publicKey
        self.createdAt = createdAt
        self.kind = kind
        self.tags = tags
        self.content = content
        self.signature = signature
    }

    private var digest: Data {
        Self.digest(publicKey: publicKey, createdAt: createdAt, kind: kind, tags: tags, content: content)
    }

    var hasItsID: Bool {
        digest.hex == id
    }

    public var isAuthentic: Bool {
        let digest = digest
        guard digest.hex == id, let signature = Data(hex: signature) else { return false }
        return AccountKey.isValid(signature, of: digest, by: publicKey)
    }

    public var line: String {
        "{" + (fields + ["\"sig\":\(Self.quoted(signature))"]).joined(separator: ",") + "}"
    }

    var unsignedLine: String {
        "{" + fields.joined(separator: ",") + "}"
    }

    private var fields: [String] {
        [
            "\"id\":\(Self.quoted(id))", "\"pubkey\":\(Self.quoted(publicKey))", "\"created_at\":\(createdAt)", "\"kind\":\(kind)",
            "\"tags\":\(Self.json(tags))", "\"content\":\(Self.quoted(content))"
        ]
    }

    public func value(of name: String) -> String? {
        tags.first { $0.count >= 2 && $0[0] == name }?[1]
    }

    public func event(marked marker: String) -> String? {
        tags.first { $0.count >= 4 && $0[0] == "e" && $0[3] == marker }?[1]
    }

    static func digest(publicKey: String, createdAt: Int, kind: Int, tags: [[String]], content: String) -> Data {
        let text = "[0,\(quoted(publicKey)),\(createdAt),\(kind),\(json(tags)),\(quoted(content))]"
        return Data(CryptoKit.SHA256.hash(data: Data(text.utf8)))
    }

    private static func json(_ tags: [[String]]) -> String {
        "[" + tags.map { "[" + $0.map(quoted).joined(separator: ",") + "]" }.joined(separator: ",") + "]"
    }

    static func quoted(_ text: String) -> String {
        var result = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": result += "\\\""
            case "\\": result += "\\\\"
            case "\n": result += "\\n"
            case "\r": result += "\\r"
            case "\t": result += "\\t"
            case "\u{08}": result += "\\b"
            case "\u{0C}": result += "\\f"
            case _ where scalar.value < 0x20: result += String(format: "\\u%04x", scalar.value)
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result + "\""
    }
}
