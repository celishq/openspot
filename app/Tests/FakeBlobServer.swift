import Foundation
import Synchronization
@testable import OpenspotCore

final class FakeBlobServer: BlobServer {
    private let blobs: Mutex<[String: Data]>
    private let given = Mutex<[String]>([])
    private let taken = Mutex<[String]>([])
    private let hold = Mutex<AsyncStream<Void>?>(nil)

    init(_ contents: [Data] = []) {
        blobs = Mutex(Dictionary(contents.map { (FileHash.hex(of: $0), $0) }) { first, _ in first })
    }

    func holdBlobs() -> AsyncStream<Void>.Continuation {
        let (stream, end) = AsyncStream.makeStream(of: Void.self)
        hold.withLock { $0 = stream }
        return end
    }

    func keep(_ data: Data, as sha256: String) {
        blobs.withLock { $0[sha256] = data }
    }

    func drop(_ sha256: String) {
        blobs.withLock { $0[sha256] = nil }
    }

    var uploaded: [String] {
        taken.withLock { $0 }
    }

    var fetched: [String] {
        given.withLock { $0 }
    }

    func has(_ sha256: String) async throws -> Bool {
        blobs.withLock { $0[sha256] != nil }
    }

    func blob(_ sha256: String) async throws -> Data? {
        given.withLock { $0.append(sha256) }
        if let held = hold.withLock({ $0 }) { for await _ in held {} }
        return blobs.withLock { $0[sha256] }
    }

    func upload(_ contents: [Data], by key: AccountKey) async throws {
        for data in contents {
            taken.withLock { $0.append(FileHash.hex(of: data)) }
            blobs.withLock { $0[FileHash.hex(of: data)] = data }
        }
    }
}
