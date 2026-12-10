import Foundation

final class Inlet: @unchecked Sendable {
    private static let chunk = 65_536

    private let descriptor: Int32
    private let queue: DispatchQueue
    private var source: (any DispatchSourceRead)?
    private var sources = 0
    private var taken = Data()
    private var readers: [CheckedContinuation<Data, Never>] = []
    private var chunkReaders: [CheckedContinuation<Data?, Never>] = []
    private var isStreaming = false
    private var isStarted = false
    private var isEnded = false
    private var isClosed = false
    private var isReleased = false

    init(descriptor: Int32, queue: DispatchQueue) {
        self.descriptor = descriptor
        self.queue = queue
    }

    func read() async -> Data {
        await withCheckedContinuation { reader in
            queue.async { [self] in
                guard !isEnded else { return reader.resume(returning: taken) }
                readers.append(reader)
                guard !isStarted else { return }
                isStarted = true
                pull()
            }
        }
    }

    func next() async -> Data? {
        await withCheckedContinuation { reader in
            queue.async { [self] in
                isStreaming = true
                guard taken.isEmpty, !isEnded else { return reader.resume(returning: takeChunk()) }
                chunkReaders.append(reader)
                isStarted = true
                if source == nil { pull() }
            }
        }
    }

    func close() {
        guard !isClosed else { return }
        isClosed = true
        end()
        release()
    }

    private func pull() {
        var buffer = [UInt8](repeating: 0, count: Self.chunk)
        while !isEnded, !isFull {
            let count = Darwin.read(descriptor, &buffer, buffer.count)
            if count > 0 {
                taken.append(contentsOf: buffer[..<count])
            } else if count < 0, errno == EAGAIN {
                waitForTheWriter()
                break
            } else if count == 0 || errno != EINTR {
                return end()
            }
        }
        guard isStreaming else { return }
        if isFull {
            source?.cancel()
            source = nil
        }
        if !taken.isEmpty, !chunkReaders.isEmpty { chunkReaders.removeFirst().resume(returning: takeChunk()) }
    }

    private var isFull: Bool {
        isStreaming && taken.count >= Self.chunk
    }

    private func takeChunk() -> Data? {
        guard !taken.isEmpty else { return nil }
        defer { taken = Data() }
        return taken
    }

    private func waitForTheWriter() {
        guard source == nil else { return }
        let made = DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: queue)
        made.setEventHandler { [self] in pull() }
        made.setCancelHandler { [self] in
            sources -= 1
            release()
        }
        sources += 1
        source = made
        made.resume()
    }

    private func end() {
        guard !isEnded else { return }
        isEnded = true
        source?.cancel()
        source = nil
        let waiting = readers
        readers = []
        for reader in waiting { reader.resume(returning: taken) }
        let chunks = chunkReaders
        chunkReaders = []
        for reader in chunks { reader.resume(returning: takeChunk()) }
    }

    private func release() {
        guard isClosed, sources == 0, !isReleased else { return }
        isReleased = true
        Darwin.close(descriptor)
    }
}
