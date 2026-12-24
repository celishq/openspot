import Foundation

public enum Countdown: Equatable, Sendable {
    case running(until: Date)
    case paused(left: TimeInterval)

    static let lastMinute = 60

    public var isRunning: Bool {
        if case .running = self { true } else { false }
    }

    public func left(at now: Date) -> TimeInterval {
        switch self {
        case .running(let due): max(due.timeIntervalSince(now), 0)
        case .paused(let left): left
        }
    }

    public func seconds(at now: Date) -> Int {
        max(0, Int((left(at: now) - 0.001).rounded(.up)))
    }

    public func text(at now: Date) -> String {
        let seconds = seconds(at: now)
        let (minutes, rest) = (seconds / 60, String(format: "%02d", seconds % 60))
        return minutes < 60 ? "\(minutes):\(rest)" : "\(minutes / 60):\(String(format: "%02d", minutes % 60)):\(rest)"
    }

    public func isEnding(at now: Date) -> Bool {
        isRunning && seconds(at: now) <= Self.lastMinute
    }

    public func nextTick(after now: Date) -> Date? {
        guard case .running(let due) = self else { return nil }
        let seconds = seconds(at: now)
        return seconds > 0 ? due.addingTimeInterval(-Double(seconds - 1)) : nil
    }

    func paused(at now: Date) -> Countdown {
        .paused(left: left(at: now))
    }

    func resumed(at now: Date) -> Countdown {
        .running(until: now.addingTimeInterval(left(at: now)))
    }
}
