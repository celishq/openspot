import Foundation

public enum Countdown: Equatable, Sendable {
    case running(until: Date)
    case paused(left: TimeInterval)

    public var isRunning: Bool {
        if case .running = self { true } else { false }
    }

    public func left(at now: Date) -> TimeInterval {
        switch self {
        case .running(let due): max(due.timeIntervalSince(now), 0)
        case .paused(let left): left
        }
    }

    func paused(at now: Date) -> Countdown {
        .paused(left: left(at: now))
    }

    func resumed(at now: Date) -> Countdown {
        .running(until: now.addingTimeInterval(left(at: now)))
    }
}
