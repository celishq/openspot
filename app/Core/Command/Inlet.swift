import Foundation

final class Inlet: ByteStream, @unchecked Sendable {
    private static let chunk = 65_536

    private let descriptor: Int32
    private let queue: DispatchQueue
    private var source: (any DispatchSourceRead)?
    private var sources = 0
    private var taken = Data()
    private var readers: [CheckedContinuation<Data, Never>] = []
    private var waiting: CheckedContinuation<Data?, Never>?
    private var isChunked = false
    private var isPaused = false
    private var isStarted = false
    private var isEnded = false
    private var isClosed = false
    private var isReleased = false

    init(descriptor: Int32, queue: DispatchQueue) {
        self.descriptor = descriptor
        self.queue = queue
    }

    func bytes() async -> Data {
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
                guard !isEnded, waiting == nil else { return reader.resume(returning: nil) }
                isChunked = true
                waiting = reader
                pullChunk()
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
        while !isEnded {
            let count = Darwin.read(descriptor, &buffer, buffer.count)
            if count > 0 {
                taken.append(contentsOf: buffer[..<count])
            } else if count < 0, errno == EAGAIN {
                return waitForTheWriter()
            } else if count == 0 || errno != EINTR {
                return end()
            }
        }
    }

    private func pullChunk() {
        guard let reader = waiting else { return pause() }
        var buffer = [UInt8](repeating: 0, count: Self.chunk)
        let count = Darwin.read(descriptor, &buffer, buffer.count)
        if count > 0 {
            waiting = nil
            pause()
            reader.resume(returning: Data(buffer[..<count]))
        } else if count < 0, errno == EAGAIN {
            waitForTheWriter()
        } else if count < 0, errno == EINTR {
            pullChunk()
        } else {
            end()
        }
    }

    private func pause() {
        guard let source, !isPaused else { return }
        isPaused = true
        source.suspend()
    }

    private func waitForTheWriter() {
        if let source {
            guard isPaused else { return }
            isPaused = false
            return source.resume()
        }
        let made = DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: queue)
        made.setEventHandler { [self] in isChunked ? pullChunk() : pull() }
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
        if isPaused {
            isPaused = false
            source?.resume()
        }
        source?.cancel()
        source = nil
        let waiting = readers
        readers = []
        for reader in waiting { reader.resume(returning: taken) }
        self.waiting?.resume(returning: nil)
        self.waiting = nil
    }

    private func release() {
        guard isClosed, sources == 0, !isReleased else { return }
        isReleased = true
        Darwin.close(descriptor)
    }
}
