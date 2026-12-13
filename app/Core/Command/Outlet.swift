import Foundation

final class Outlet: @unchecked Sendable {
    enum Fault: Sendable {
        case broken
        case stalled
    }

    private static let chunk = 65_536

    private let descriptor: Int32
    private let queue: DispatchQueue
    private let limits: CommandConnection.Limits
    private let clock: RunClock
    var failed: (@Sendable (Fault) -> Void)?
    private var pending = Data()
    private var sent = 0
    private var source: (any DispatchSourceWrite)?
    private var sources = 0
    private var stall = 0
    private var isStalling = false
    private var drains: [CheckedContinuation<Bool, Never>] = []
    private var isClosed = false
    private var isReleased = false

    init(descriptor: Int32, queue: DispatchQueue, limits: CommandConnection.Limits, clock: RunClock) {
        self.descriptor = descriptor
        self.queue = queue
        self.limits = limits
        self.clock = clock
    }

    func write(_ bytes: Data) {
        guard !bytes.isEmpty else { return }
        queue.async { [self] in
            guard !isClosed else { return }
            guard pending.count - sent <= limits.output else { return fail(.stalled) }
            pending.append(bytes)
            flush()
        }
    }

    func drained() async -> Bool {
        await withCheckedContinuation { drain in
            queue.async { [self] in
                if isClosed || sent == pending.count { drain.resume(returning: !isClosed) } else { drains.append(drain) }
            }
        }
    }

    func close() {
        guard !isClosed else { return }
        isClosed = true
        stall += 1
        pending = Data()
        sent = 0
        tell(isDrained: false)
        source?.cancel()
        source = nil
        release()
    }

    private func fail(_ fault: Fault) {
        guard let failed else { return close() }
        self.failed = nil
        failed(fault)
    }

    private func flush() {
        var hasMoved = false
        while !isClosed, sent < pending.count {
            let count = pending.withUnsafeBytes { Darwin.write(descriptor, $0.baseAddress! + sent, $0.count - sent) }
            if count > 0 {
                sent += count
                hasMoved = true
            } else if count < 0, errno == EAGAIN {
                dropWhatWasSent()
                return waitForTheReader(hasMoved: hasMoved)
            } else if count >= 0 || errno != EINTR {
                return fail(.broken)
            }
        }
        guard !isClosed else { return }
        pending = Data()
        sent = 0
        stall += 1
        isStalling = false
        source?.cancel()
        source = nil
        tell(isDrained: true)
    }

    private func dropWhatWasSent() {
        guard sent >= Self.chunk, sent >= pending.count - sent else { return }
        pending = Data(pending[sent...])
        sent = 0
    }

    private func waitForTheReader(hasMoved: Bool) {
        if source == nil {
            let made = DispatchSource.makeWriteSource(fileDescriptor: descriptor, queue: queue)
            made.setEventHandler { [self] in flush() }
            made.setCancelHandler { [self] in
                sources -= 1
                release()
            }
            sources += 1
            source = made
            made.resume()
        }
        guard hasMoved || !isStalling else { return }
        stall += 1
        isStalling = true
        let mark = stall
        clock.after(limits.reader) { [weak self] in
            guard let self else { return }
            queue.async { if self.stall == mark { self.fail(.stalled) } }
        }
    }

    private func tell(isDrained: Bool) {
        let waiting = drains
        drains = []
        for drain in waiting { drain.resume(returning: isDrained) }
    }

    private func release() {
        guard isClosed, sources == 0, !isReleased else { return }
        isReleased = true
        Darwin.close(descriptor)
    }
}
