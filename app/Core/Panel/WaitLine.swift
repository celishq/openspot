import Foundation
import Observation

@MainActor
@Observable
public final class WaitLine {
    static let pause: Duration = .milliseconds(300)

    public private(set) var words: HintWords?
    @ObservationIgnored private var waits: [UUID: String] = [:]
    @ObservationIgnored private var shown: UUID?
    @ObservationIgnored private let clock: RunClock

    public init(clock: RunClock = RunClock()) {
        self.clock = clock
    }

    func start(_ wait: String?, or words: String) -> UUID {
        let id = UUID()
        waits[id] = "\(wait ?? words)…"
        Task { [weak self, clock] in
            try? await clock.sleep(Self.pause, .milliseconds(50))
            guard let self, let words = waits[id] else { return }
            shown = id
            let hint = HintWords(words)
            if self.words != hint { self.words = hint }
        }
        return id
    }

    func end(_ id: UUID) {
        waits[id] = nil
        guard shown == id else { return }
        shown = nil
        if words != nil { words = nil }
    }
}
