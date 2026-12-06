import Foundation
import Synchronization
@testable import OpenspotCore

@MainActor
final class FakeClock {
    private struct Sleep {
        let id: Int
        let due: Date
        let wake: CheckedContinuation<Void, Error>
    }

    private struct Timer {
        let id: Int
        let due: Date
        let work: @Sendable () -> Void
    }

    private struct State {
        var time = Date(timeIntervalSince1970: 1000)
        var timers: [Timer] = []
        var made = 0
        var sleeps: [Sleep] = []
        var count = 0
    }

    private final class Shared: Sendable {
        let state = Mutex(State())

        func withLock<T>(_ body: (inout State) -> T) -> T {
            state.withLock { body(&$0) }
        }
    }

    private nonisolated let shared = Shared()
    private(set) var tolerances: [Duration?] = []
    private let isReal: Bool

    init(isReal: Bool = false) {
        self.isReal = isReal
    }

    nonisolated var time: Date {
        shared.withLock { $0.time }
    }

    var value: RunClock {
        RunClock(now: { [shared] in shared.withLock { $0.time } }, sleep: { duration, tolerance in
            self.tolerances.append(tolerance)
            try await self.sleep(duration)
        }, after: { [shared, isReal] seconds, work in
            let id = shared.withLock { shared in
                shared.made += 1
                shared.timers.append(Timer(id: shared.made, due: shared.time.addingTimeInterval(seconds), work: work))
                return shared.made
            }
            if isReal { DispatchQueue.global().asyncAfter(deadline: .now() + max(0, seconds)) { Self.fire(id, in: shared) } }
        })
    }

    var sleepCount: Int {
        shared.withLock { $0.sleeps.count }
    }

    nonisolated var timerCount: Int {
        shared.withLock { $0.timers.count }
    }

    func isSleeping(for seconds: TimeInterval) -> Bool {
        shared.withLock { shared in shared.sleeps.contains { abs($0.due.timeIntervalSince(shared.time) - seconds) < 0.001 } }
    }

    nonisolated func hasTimer(for seconds: TimeInterval) -> Bool {
        shared.withLock { shared in shared.timers.contains { abs($0.due.timeIntervalSince(shared.time) - seconds) < 0.001 } }
    }

    func advance(by seconds: TimeInterval) {
        let (timers, sleeps) = shared.withLock { shared in
            shared.time = shared.time.addingTimeInterval(seconds)
            let due = shared.timers.filter { $0.due <= shared.time }.sorted { $0.due < $1.due }
            shared.timers.removeAll { $0.due <= shared.time }
            let woken = shared.sleeps.filter { $0.due <= shared.time }.sorted { $0.due < $1.due }
            shared.sleeps.removeAll { $0.due <= shared.time }
            return (due, woken)
        }
        timers.forEach { $0.work() }
        sleeps.forEach { $0.wake.resume() }
    }

    private nonisolated static func fire(_ id: Int, in shared: Shared) {
        let timer = shared.withLock { shared in
            shared.timers.firstIndex { $0.id == id }.map { shared.timers.remove(at: $0) }
        }
        timer?.work()
    }

    private func sleep(_ duration: Duration) async throws {
        let seconds = Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
        let id = shared.withLock { shared in
            shared.count += 1
            return shared.count
        }
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (wake: CheckedContinuation<Void, Error>) in
                let isAdded = shared.withLock { shared in
                    guard !Task.isCancelled else { return false }
                    shared.sleeps.append(Sleep(id: id, due: shared.time.addingTimeInterval(seconds), wake: wake))
                    return true
                }
                if !isAdded {
                    wake.resume(throwing: CancellationError())
                } else if isReal {
                    wakeLater(id, after: duration)
                }
            }
        } onCancel: { [shared] in
            Self.take(id, from: shared)?.wake.resume(throwing: CancellationError())
        }
    }

    private func wakeLater(_ id: Int, after duration: Duration) {
        Task { [shared] in
            try? await RunClock().sleep(duration, nil)
            Self.take(id, from: shared)?.wake.resume()
        }
    }

    private nonisolated static func take(_ id: Int, from shared: Shared) -> Sleep? {
        shared.withLock { shared in
            shared.sleeps.firstIndex { $0.id == id }.map { shared.sleeps.remove(at: $0) }
        }
    }
}
