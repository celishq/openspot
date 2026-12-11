import Foundation

final class CommandConnection: @unchecked Sendable {
    struct Limits: Sendable {
        var caller: TimeInterval = 5
        var reader = CommandOutput.readerLimit
        var line = 8 << 20
        var output = 64 << 20
    }

    private static let chunk = 65_536
    private static let lineEnd = UInt8(ascii: "\n")

    private let descriptor: Int32
    private let limits: Limits
    private let queue = DispatchQueue(label: "dev.openspot.api.call")
    private let reads: any DispatchSourceRead
    private var writes: (any DispatchSourceWrite)?
    private var sources = 1
    private var incoming = Data()
    private var outgoing = Data()
    private var sent = 0
    private var stall: DispatchWorkItem?
    private var asked: (@Sendable (CommandConnection, Data, [Int32]) -> Void)?
    private var handed: [Int32] = []
    private var closed: (@Sendable () -> Void)?
    private var isClosed = false
    private var isEnding = false

    init(descriptor: Int32, limits: Limits, asked: @escaping @Sendable (CommandConnection, Data, [Int32]) -> Void) {
        self.descriptor = descriptor
        self.limits = limits
        self.asked = asked
        _ = fcntl(descriptor, F_SETFL, fcntl(descriptor, F_GETFL) | O_NONBLOCK)
        SocketOption.quiet(descriptor)
        reads = DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: queue)
        reads.setEventHandler { [self] in receive() }
        reads.setCancelHandler { [self] in release() }
        queue.asyncAfter(deadline: .now() + limits.caller) { [weak self] in self?.askWithWhatCame() }
        reads.resume()
    }

    func listen(closed: @escaping @Sendable () -> Void) {
        queue.async { [self] in
            if isClosed { closed() } else { self.closed = closed }
        }
    }

    func end(_ reply: [String: Any]) {
        guard let encoded = try? JSONSerialization.data(withJSONObject: reply, options: [.withoutEscapingSlashes]) else { return cut() }
        queue.async { [self] in
            guard !isClosed, !isEnding else { return }
            isEnding = true
            outgoing.append(encoded)
            outgoing.append(Self.lineEnd)
            flush()
        }
    }

    func cut() {
        queue.async { [self] in close() }
    }

    private func flush() {
        var hasMoved = false
        while !isClosed, sent < outgoing.count {
            let count = outgoing.withUnsafeBytes { write(descriptor, $0.baseAddress! + sent, $0.count - sent) }
            if count > 0 {
                sent += count
                hasMoved = true
            } else if errno == EAGAIN {
                dropWhatWasSent()
                return waitForTheReader(hasMoved: hasMoved)
            } else if errno != EINTR {
                return close()
            }
        }
        guard !isClosed else { return }
        outgoing = Data()
        sent = 0
        stall?.cancel()
        stall = nil
        writes?.cancel()
        writes = nil
        if isEnding { close() }
    }

    private func dropWhatWasSent() {
        guard sent >= Self.chunk, sent >= outgoing.count - sent else { return }
        outgoing = Data(outgoing[sent...])
        sent = 0
    }

    private func waitForTheReader(hasMoved: Bool) {
        if writes == nil {
            let source = DispatchSource.makeWriteSource(fileDescriptor: descriptor, queue: queue)
            source.setEventHandler { [self] in flush() }
            source.setCancelHandler { [self] in release() }
            sources += 1
            writes = source
            source.resume()
        }
        guard hasMoved || stall == nil else { return }
        stall?.cancel()
        let item = DispatchWorkItem { [weak self] in self?.close() }
        stall = item
        queue.asyncAfter(deadline: .now() + limits.reader, execute: item)
    }

    private func receive() {
        var bytes = [UInt8](repeating: 0, count: Self.chunk)
        while !isClosed {
            let (count, descriptors) = SocketRights.receive(on: descriptor, into: &bytes)
            keep(descriptors)
            if count > 0 {
                incoming.append(contentsOf: bytes[..<count])
                takeLines()
                if incoming.count > limits.line { close() }
            } else if count == 0 || (errno != EAGAIN && errno != EINTR) {
                close()
            } else if errno == EAGAIN {
                return
            }
        }
    }

    private func takeLines() {
        while !isClosed, let end = incoming.firstIndex(of: Self.lineEnd) {
            let line = Data(incoming[incoming.startIndex..<end])
            incoming = Data(incoming[(end + 1)...])
            take(line)
        }
    }

    private func keep(_ descriptors: [Int32]) {
        for descriptor in descriptors {
            if asked != nil, handed.count < 3 { handed.append(descriptor) } else { Darwin.close(descriptor) }
        }
    }

    private func take(_ line: Data) {
        guard let asked else { return }
        self.asked = nil
        let given = handed
        handed = []
        asked(self, line, given)
    }

    private func askWithWhatCame() {
        guard !isClosed, asked != nil else { return }
        let line = incoming
        incoming = Data()
        take(line)
    }

    private func close() {
        guard !isClosed else { return }
        isClosed = true
        stall?.cancel()
        stall = nil
        incoming = Data()
        outgoing = Data()
        sent = 0
        asked = nil
        handed.forEach { Darwin.close($0) }
        handed = []
        writes?.cancel()
        writes = nil
        reads.cancel()
        closed?()
        closed = nil
    }

    private func release() {
        sources -= 1
        if sources == 0 { Darwin.close(descriptor) }
    }
}
