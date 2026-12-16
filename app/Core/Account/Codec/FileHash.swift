import CryptoKit
import Foundation

public enum FileHash {
    public static let prefix = "sha256:"

    public static func hex(of data: Data) -> String {
        Data(SHA256.hash(data: data)).hex
    }

    public static func name(of data: Data) -> String {
        prefix + hex(of: data)
    }

    public static func isName(_ text: String) -> Bool {
        text.count == prefix.count + 64 && text.hasPrefix(prefix) && text.dropFirst(prefix.count).allSatisfy { "0123456789abcdef".contains($0) }
    }

    public static func blobName(of hash: String) -> String {
        String(hash.dropFirst(prefix.count))
    }

    public static func readBlob(_ hash: String, in folder: URL) -> Data? {
        guard isName(hash) else { return nil }
        return (try? Data(contentsOf: folder.appendingPathComponent(blobName(of: hash)))).flatMap { name(of: $0) == hash ? $0 : nil }
    }
}
