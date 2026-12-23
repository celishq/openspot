import Foundation

public struct StoreRelease: Equatable, Sendable {
    public static let kind = 1063
    static let type = "application/x-ndjson"
    static let proofTag = "proof"
    static let manifestTag = "manifest"

    public let event: NostrEvent
    public let proof: SpotProof
    public let manifestText: String
    public let manifest: Manifest

    public static func sign(proof: SpotProof, manifest: String, blossom: URL, by key: AccountKey, at date: Date = Date()) throws -> StoreRelease {
        let text = proof.text
        let bytes = Data(text.utf8)
        let hash = FileHash.hex(of: bytes)
        let tags = [
            ["x", hash], ["m", type], ["size", String(bytes.count)], ["url", blossom.appendingPathComponent(hash).absoluteString],
            ["i", proof.last.spot], ["version", String(proof.last.version)], [proofTag, text], [manifestTag, manifest],
        ]
        return try StoreRelease(event: NostrEvent.sign(kind: kind, tags: tags, content: "", by: key, at: date))
    }

    public init(event: NostrEvent) throws {
        guard event.kind == Self.kind, event.isAuthentic else { throw SpotError.fault("A store release does not match its signature.") }
        guard let text = event.value(of: Self.proofTag), let manifest = event.value(of: Self.manifestTag) else {
            throw SpotError.fault("A store release does not carry its proof and its spot.toml.")
        }
        guard event.value(of: "x") == FileHash.hex(of: Data(text.utf8)) else { throw SpotError.fault("A store release names another proof than the one it carries.") }
        let proof = try SpotProof(text: text)
        guard event.publicKey == proof.last.event.publicKey else {
            throw SpotError.fault("A store release is not signed by the key that signed the spot's last release.")
        }
        guard event.value(of: "i") == proof.last.spot, event.value(of: "version") == String(proof.last.version) else {
            throw SpotError.fault("A store release names another spot or version than its proof.")
        }
        guard proof.last.files.first(where: { $0.path == Manifest.fileName })?.hash == FileHash.name(of: Data(manifest.utf8)) else {
            throw SpotError.fault("The spot.toml of a store release is not the one its proof names.")
        }
        self.event = event
        self.proof = proof
        manifestText = manifest
        self.manifest = Manifest(text: manifest, folder: SpotID(proof.last.spot).folderName)
    }

    public var id: String {
        event.id
    }

    public var last: Release {
        proof.last
    }

    public var title: String {
        manifest.title ?? last.spot
    }

    var titleAndVersion: String {
        "\(title) Version \(last.version)"
    }
}
