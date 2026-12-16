import Foundation
import Observation

@MainActor
@Observable
public final class Notes {
    static let pause: TimeInterval = 0.5
    private static let leeway: Duration = .seconds(1)

    public private(set) var stack = NoteStack()
    @ObservationIgnored weak var surface: NoteSurface?
    @ObservationIgnored private var waits: [PanelNote.ID: CheckedContinuation<NoteEnd, Never>] = [:]
    @ObservationIgnored private var seen = Date.distantPast
    @ObservationIgnored private let clock: RunClock

    init(clock: RunClock) {
        self.clock = clock
    }

    public var shown: PanelNote? {
        stack.shown
    }

    public func wait(for note: PanelNote) async -> NoteEnd {
        let expiry = Task { [weak self, clock] in
            try await clock.sleep(until: note.due, leeway: Self.leeway)
            self?.end(note.id, .expired)
        }
        defer { expiry.cancel() }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { waiting in
                guard !Task.isCancelled else { return waiting.resume(returning: .stopped) }
                var next = stack
                guard next.add(note) else { return waiting.resume(returning: .full) }
                waits[note.id] = waiting
                take(next)
            }
        } onCancel: {
            Task { @MainActor [weak self] in self?.end(note.id, .stopped) }
        }
    }

    func isWaiting(_ id: PanelNote.ID) -> Bool {
        waits[id] != nil
    }

    func takesPress(on id: PanelNote.ID) -> Bool {
        shown?.id == id && isWaiting(id) && clock.now().timeIntervalSince(seen) >= Self.pause
    }

    func see() {
        seen = clock.now()
    }

    func show(_ id: PanelNote.ID) {
        var next = stack
        next.show(id)
        take(next)
    }

    func step(by steps: Int) {
        var next = stack
        next.step(by: steps)
        take(next)
    }

    func end(_ id: PanelNote.ID, _ end: NoteEnd) {
        guard let waiting = waits.removeValue(forKey: id) else { return }
        waiting.resume(returning: end)
        surface?.noteEnded(id)
    }

    func dropEnded() {
        var next = stack
        next.remove(Set(next.notes.map(\.id).filter { !isWaiting($0) }))
        take(next)
    }

    private func take(_ next: NoteStack) {
        guard next != stack else { return }
        if next.shown?.id != shown?.id { see() }
        guard let surface else { return stack = next }
        surface.turnNotes { stack = next }
    }
}
