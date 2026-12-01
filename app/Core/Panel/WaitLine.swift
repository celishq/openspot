import Foundation
import Observation

@MainActor
@Observable
public final class WaitLine {
    public struct Wait: Equatable, Sendable {
        public let words: String
        public let run: String?
    }

    static let pause: Duration = .milliseconds(300)

    public private(set) var shown: Wait?
    @ObservationIgnored private var waits: [UUID: Wait] = [:]
    @ObservationIgnored private var shownID: UUID?
    @ObservationIgnored private let clock: RunClock

    public init(clock: RunClock = RunClock()) {
        self.clock = clock
    }

    public var footWords: HintWords? {
        shown.flatMap { $0.run == nil ? HintWords($0.words) : nil }
    }

    public func words(of run: String) -> String? {
        shown.flatMap { $0.run == run ? $0.words : nil }
    }

    func start(_ wait: String?, or words: String, on run: String? = nil) -> UUID {
        let id = UUID()
        waits[id] = Wait(words: "\(wait ?? words)…", run: run)
        Task { [weak self, clock] in
            try? await clock.sleep(Self.pause, .milliseconds(50))
            guard let self, let wait = waits[id] else { return }
            shownID = id
            if shown != wait { shown = wait }
        }
        return id
    }

    func end(_ id: UUID) {
        waits[id] = nil
        guard shownID == id else { return }
        shownID = nil
        if shown != nil { shown = nil }
    }
}
