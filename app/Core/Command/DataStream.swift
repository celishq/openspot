import Foundation
import os

public final class DataStream: ByteStream {
    private let read: @Sendable () async -> Data
    private let isTaken = OSAllocatedUnfairLock(initialState: false)

    public init(reading read: @escaping @Sendable () async -> Data) {
        self.read = read
    }

    public convenience init(_ data: Data = Data()) {
        self.init { data }
    }

    public convenience init(_ text: String) {
        self.init(Data(text.utf8))
    }

    public func next() async -> Data? {
        guard !isTaken.withLock({ taken in defer { taken = true }; return taken }) else { return nil }
        let read = await read()
        return read.isEmpty ? nil : read
    }

    public func bytes() async -> Data {
        await read()
    }
}
