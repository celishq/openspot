import Foundation

final class FileStream: ByteStream, @unchecked Sendable {
    static let chunk = 1 << 20
    private let lock = NSLock()
    private var path: String?
    private var handle: FileHandle?

    init(_ path: String) {
        self.path = path
    }

    func next() -> Data? {
        lock.withLock {
            guard let path else { return nil }
            if handle == nil { handle = FileHandle(forReadingAtPath: path) }
            if let piece = try? handle?.read(upToCount: Self.chunk), !piece.isEmpty { return piece }
            try? handle?.close()
            handle = nil
            self.path = nil
            return nil
        }
    }
}
