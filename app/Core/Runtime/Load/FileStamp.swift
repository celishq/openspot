import CryptoKit
import Foundation

public struct FileStamp: Hashable, Sendable {
    private let values: [Int]

    init(_ values: [Int]) {
        self.values = values
    }

    init(entryAt path: String) {
        var info = stat()
        guard stat(path, &info) == 0 else { self.init([]); return }
        self.init([
            Int(info.st_mode & S_IFMT), Int(info.st_dev), Int(info.st_ino), Int(info.st_mode), Int(info.st_size),
            info.st_ctimespec.tv_sec, info.st_ctimespec.tv_nsec, info.st_mtimespec.tv_sec, info.st_mtimespec.tv_nsec
        ])
    }

    var isFolder: Bool { values.first == Int(S_IFDIR) }

    var version: String {
        let bytes = values.flatMap { withUnsafeBytes(of: Int64($0).littleEndian, Array.init) }
        return SHA256.hash(data: bytes).prefix(4).map { String(format: "%02x", $0) }.joined()
    }

    static func + (first: FileStamp, second: FileStamp) -> FileStamp {
        FileStamp(first.values + second.values)
    }
}
