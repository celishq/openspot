import CryptoKit
import Foundation

struct FrameMark: Equatable {
    private let size: Int
    private let digest: SHA256.Digest

    init(_ text: String) {
        var text = text
        size = text.utf8.count
        digest = text.withUTF8 { SHA256.hash(data: UnsafeRawBufferPointer($0)) }
    }

    func marks(_ text: String) -> Bool {
        text.utf8.count == size && FrameMark(text) == self
    }
}
