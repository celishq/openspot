import Foundation

@MainActor
final class DueWatch {
    private let clock: RunClock
    private let leeway: Duration?
    private var task: Task<Void, Never>?
    private(set) var due: Date?

    init(clock: RunClock, leeway: Duration? = nil) {
        self.clock = clock
        self.leeway = leeway
    }

    var isWaiting: Bool {
        task != nil
    }

    func wait(until due: Date?, then work: @escaping @MainActor () -> Void) {
        stop()
        self.due = due
        guard let due else { return }
        task = Task { [weak self, clock, leeway] in
            try? await clock.sleep(until: due, leeway: leeway)
            guard !Task.isCancelled else { return }
            self?.task = nil
            self?.due = nil
            work()
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        due = nil
    }
}
