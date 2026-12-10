import Foundation

final class HandedStreams: @unchecked Sendable {
    let isPiped: Bool
    let isTerminal: Bool
    private let descriptors: [Int32]
    private let flags: [Int32]
    private let queue = DispatchQueue(label: "dev.openspot.api.streams")
    private let input: Inlet
    private let output: Outlet
    private let errors: Outlet
    private var isClosed = false
    private var watcher: (@Sendable (Outlet.Fault) -> Void)?

    init?(_ descriptors: [Int32], limits: CommandConnection.Limits, clock: RunClock = RunClock()) {
        guard descriptors.count == 3 else {
            descriptors.forEach { Darwin.close($0) }
            return nil
        }
        signal(SIGPIPE, SIG_IGN)
        self.descriptors = descriptors
        flags = descriptors.map { fcntl($0, F_GETFL) }
        for (descriptor, flag) in zip(descriptors, flags) where flag >= 0 { _ = fcntl(descriptor, F_SETFL, flag | O_NONBLOCK) }
        var info = stat()
        isPiped = fstat(descriptors[0], &info) == 0 && (info.st_mode & S_IFMT == S_IFIFO || info.st_mode & S_IFMT == S_IFREG)
        isTerminal = isatty(descriptors[1]) == 1
        input = Inlet(descriptor: descriptors[0], queue: queue)
        output = Outlet(descriptor: descriptors[1], queue: queue, limits: limits, clock: clock)
        errors = Outlet(descriptor: descriptors[2], queue: queue, limits: limits, clock: clock)
        let failed: @Sendable (Outlet.Fault) -> Void = { [weak self] fault in self?.fail(fault) }
        output.failed = failed
        errors.failed = failed
    }

    func watch(failed: @escaping @Sendable (Outlet.Fault) -> Void) {
        queue.async { [self] in watcher = failed }
    }

    private func fail(_ fault: Outlet.Fault) {
        closeOnQueue()
        watcher?(fault)
        watcher = nil
    }

    func read() async -> Data {
        await input.read()
    }

    func outputCopy() -> FileHandle? {
        queue.sync {
            guard !isClosed else { return nil }
            let copy = fcntl(descriptors[1], F_DUPFD_CLOEXEC, 0)
            return copy < 0 ? nil : FileHandle(fileDescriptor: copy, closeOnDealloc: true)
        }
    }

    func next() async -> Data? {
        await input.next()
    }

    func drained() async -> Bool {
        await output.drained()
    }

    func write(_ bytes: Data, isError: Bool) {
        (isError ? errors : output).write(bytes)
    }

    func finish() async -> Bool {
        guard await output.drained(), await errors.drained() else { return false }
        return await withCheckedContinuation { done in
            queue.async { [self] in
                let wasOpen = !isClosed
                closeOnQueue()
                done.resume(returning: wasOpen)
            }
        }
    }

    func close() {
        queue.async { [self] in closeOnQueue() }
    }

    private func closeOnQueue() {
        guard !isClosed else { return }
        isClosed = true
        for (descriptor, flag) in zip(descriptors, flags) where flag >= 0 { _ = fcntl(descriptor, F_SETFL, flag) }
        input.close()
        output.close()
        errors.close()
    }
}
