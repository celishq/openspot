import Foundation

final class InlineCall: @unchecked Sendable {
    enum Outcome: @unchecked Sendable {
        case frame(String)
        case failed(Error)
        case dropped
    }

    let arguments: [String]
    let variables: [String: String]
    let input: String?
    let reason: String?
    let limit: RunLimit?
    let opened: OpenCall?
    let request: SpotCaller.Request?
    private let lock = NSLock()
    private let arrival = DispatchSemaphore(value: 0)
    private var outcome: Outcome?
    private var later: (@Sendable (Outcome) -> Void)?
    private var tasks: [UUID: Task<Void, Never>] = [:]
    private var isFinished = false

    init(arguments: [String], variables: [String: String] = [:], input: String? = nil, reason: String? = nil, limit: TimeInterval? = nil, opened: OpenCall? = nil, request: SpotCaller.Request? = nil, clock: RunClock = RunClock()) {
        self.limit = limit.map { RunLimit(seconds: $0, clock: clock) }
        self.opened = opened
        self.request = request
        self.arguments = arguments
        self.variables = variables
        self.input = input
        self.reason = reason
    }

    var isDone: Bool {
        lock.withLock { isFinished }
    }

    func begin() {
        limit?.start { [weak self] in self?.finish(.failed(SpotError.timedOut)) }
    }

    func stop() {
        finish(.dropped)
    }

    func hold(_ task: Task<Void, Never>, as id: UUID) {
        let isLate = lock.withLock {
            if !isFinished { tasks[id] = task }
            return isFinished
        }
        if isLate { task.cancel() }
    }

    func release(_ id: UUID) {
        lock.withLock { tasks[id] = nil }
    }

    func finish(_ outcome: Outcome) {
        lock.lock()
        guard !isFinished else { return lock.unlock() }
        isFinished = true
        let held = tasks.values
        tasks = [:]
        defer {
            limit?.stop()
            held.forEach { $0.cancel() }
        }
        if let later {
            self.later = nil
            lock.unlock()
            return later(outcome)
        }
        self.outcome = outcome
        lock.unlock()
        arrival.signal()
    }

    func wait(until deadline: DispatchTime, later: @escaping @Sendable (Outcome) -> Void) -> Outcome? {
        _ = arrival.wait(timeout: deadline)
        return lock.withLock {
            if let outcome { return outcome }
            self.later = later
            return nil
        }
    }

    func outcome() async -> Outcome {
        await withCheckedContinuation { continuation in
            if let outcome = wait(until: .now(), later: { continuation.resume(returning: $0) }) { continuation.resume(returning: outcome) }
        }
    }
}
