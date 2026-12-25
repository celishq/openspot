import Foundation
@testable import OpenspotCore

actor PipedBytes: ByteStream {
    private var chunks: AsyncStream<Data>.Iterator
    private(set) var taken = 0

    init(_ stream: AsyncStream<Data>) {
        chunks = stream.makeAsyncIterator()
    }

    func next() async -> Data? {
        var reader = chunks
        let chunk = await reader.next(isolation: self)
        chunks = reader
        if chunk != nil { taken += 1 }
        return chunk
    }
}
