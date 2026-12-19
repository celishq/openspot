import CryptoKit
import Foundation
import Synchronization

final class TimelineSeal: Sendable {
    private let key: TimelineKey
    private let kept = Mutex<SymmetricKey?>(nil)

    init(key: TimelineKey) {
        self.key = key
    }

    func seal(_ data: Data) -> Data? {
        symmetric().flatMap { try? AES.GCM.seal(data, using: $0).combined }
    }

    func open(_ data: Data) -> Data? {
        guard let key = symmetric(), let box = try? AES.GCM.SealedBox(combined: data) else { return nil }
        return try? AES.GCM.open(box, using: key)
    }

    func line(of entry: TimelineEntry) -> Data? {
        (try? JSONEncoder().encode(entry)).flatMap(seal).map { $0.base64EncodedData() }
    }

    func entries(in day: Data) -> [(entry: TimelineEntry, isPlain: Bool)] {
        day.split(separator: UInt8(ascii: "\n")).compactMap(entry(in:))
    }

    private func entry(in line: some DataProtocol) -> (entry: TimelineEntry, isPlain: Bool)? {
        let data = Data(line)
        if data.first == UInt8(ascii: "{") { return (try? JSONDecoder().decode(TimelineEntry.self, from: data)).map { ($0, true) } }
        guard let bytes = Data(base64Encoded: data), let open = open(bytes) else { return nil }
        return (try? JSONDecoder().decode(TimelineEntry.self, from: open)).map { ($0, false) }
    }

    private func symmetric() -> SymmetricKey? {
        kept.withLock { kept in
            if kept == nil { kept = try? key.read() }
            return kept
        }
    }
}
