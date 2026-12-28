import Foundation

@MainActor
public final class Ring {
    public typealias Voice = @MainActor (Chime) -> @MainActor () -> Void

    static let longest: TimeInterval = 300

    private var silence: (@MainActor () -> Void)?
    private var ending: Task<Void, Never>?

    init(_ chime: Chime, by voice: Voice, clock: RunClock) {
        silence = voice(chime)
        guard chime.repeats == .untilClicked else { return }
        let due = clock.now().addingTimeInterval(Self.longest)
        ending = Task { [weak self] in
            do { try await clock.sleep(until: due, leeway: Toasts.leeway) } catch { return }
            guard !Task.isCancelled else { return }
            self?.stop()
        }
    }

    func stop() {
        ending?.cancel()
        ending = nil
        silence?()
        silence = nil
    }
}
