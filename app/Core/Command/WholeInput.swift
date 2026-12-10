import Foundation
import Synchronization

final class WholeInput: Sendable {
    private let read: @Sendable () async -> Data
    private let isTaken = Mutex(false)

    init(_ read: @escaping @Sendable () async -> Data) {
        self.read = read
    }

    func next() async -> Data? {
        let wasTaken = isTaken.withLock { isTaken in
            defer { isTaken = true }
            return isTaken
        }
        guard !wasTaken else { return nil }
        let bytes = await read()
        return bytes.isEmpty ? nil : bytes
    }
}
