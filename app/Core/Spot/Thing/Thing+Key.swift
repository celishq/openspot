import CryptoKit
import Foundation

extension Thing {
    var key: String {
        let kind = switch payload {
        case .files: Kind.file
        case .url: Kind.url
        case .text: Kind.text
        }
        let bytes = Data(([kind.rawValue] + texts).joined(separator: "\n").utf8)
        return SHA256.hash(data: bytes).prefix(8).map { String(format: "%02x", $0) }.joined()
    }
}
