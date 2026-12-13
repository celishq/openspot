import Foundation

@MainActor
final class Delay {
    private let clock: RunClock
    private var task: Task<Void, Never>?

    init(clock: RunClock = RunClock()) {
        self.clock = clock
    }

    var isPending: Bool { task != nil }

    func after(_ wait: Duration, leeway: Duration? = nil, _ act: @escaping @MainActor () -> Void) {
        task?.cancel()
        let clock = clock
        task = Task { [weak self] in
            if wait > .zero {
                do { try await clock.sleep(wait, leeway.map { min(wait / 10, $0) } ?? wait / 10) } catch { return }
            }
            guard !Task.isCancelled else { return }
            self?.task = nil
            act()
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }
}
