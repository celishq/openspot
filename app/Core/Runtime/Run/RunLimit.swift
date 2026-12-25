import Foundation

public final class RunLimit: @unchecked Sendable {
    public enum Span: Sendable {
        case firstFrame
        case silence
        case wholeRun
    }

    struct Rule: Equatable, Sendable {
        let seconds: TimeInterval
        let span: Span
    }

    private let seconds: TimeInterval
    private let span: Span
    private let clock: RunClock
    private let lock = NSLock()
    private var onEnd: (@Sendable () -> Void)?
    private var end: Date?
    private var holds = 0
    private var heldSince: Date?
    private var turn = 0

    init(seconds: TimeInterval, span: Span = .firstFrame, clock: RunClock) {
        self.seconds = seconds
        self.span = span
        self.clock = clock
    }

    func start(_ onEnd: @escaping @Sendable () -> Void) {
        lock.withLock {
            self.onEnd = onEnd
            end = clock.now().addingTimeInterval(seconds)
        }
        arm()
    }

    func heard() {
        switch span {
        case .firstFrame: stop()
        case .silence: renew()
        case .wholeRun: break
        }
    }

    private func renew() {
        let isRenewed = lock.withLock {
            guard end != nil, holds == 0 else { return false }
            turn += 1
            end = clock.now().addingTimeInterval(seconds)
            return true
        }
        if isRenewed { arm() }
    }

    func hold() {
        lock.withLock {
            holds += 1
            guard holds == 1 else { return }
            heldSince = clock.now()
            turn += 1
        }
    }

    func release() {
        let isFree = lock.withLock {
            holds = max(0, holds - 1)
            guard holds == 0, let since = heldSince else { return false }
            heldSince = nil
            turn += 1
            end = end?.addingTimeInterval(clock.now().timeIntervalSince(since))
            return true
        }
        if isFree { arm() }
    }

    func stop() {
        lock.withLock {
            turn += 1
            end = nil
            onEnd = nil
        }
    }

    private func arm() {
        let (armed, end) = lock.withLock { (turn, holds == 0 ? end : nil) }
        guard let end else { return }
        clock.after(end.timeIntervalSince(clock.now())) { [weak self] in self?.pass(armed) }
    }

    private func pass(_ armed: Int) {
        let onEnd = lock.withLock { turn == armed && holds == 0 ? self.onEnd : nil }
        onEnd?()
    }
}
