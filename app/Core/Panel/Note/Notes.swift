import Foundation
import Observation

@MainActor
@Observable
public final class Notes {
    static let pause: TimeInterval = 0.5
    private static let leeway: Duration = .seconds(1)

    public private(set) var stack = NoteStack()
    @ObservationIgnored weak var surface: NoteSurface?
    @ObservationIgnored private var limits: [PanelNote.ID: Task<Void, Error>] = [:]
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
        guard !note.isNews else { return add(note) ? .shown : .full }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { waiting in
                guard !Task.isCancelled else { return waiting.resume(returning: .stopped) }
                guard add(note) else { return waiting.resume(returning: .full) }
                waits[note.id] = waiting
            }
        } onCancel: {
            Task { @MainActor [weak self] in self?.end(note.id, .stopped) }
        }
    }

    private func add(_ note: PanelNote) -> Bool {
        var next = stack
        guard next.add(note) else { return false }
        for left in stack.notes where !next.notes.contains(left) { limits.removeValue(forKey: left.id)?.cancel() }
        limits[note.id] = Task { [weak self, clock] in
            try await clock.sleep(until: note.due, leeway: Self.leeway)
            self?.end(note.id, .expired)
        }
        take(next)
        return true
    }

    func isLive(_ id: PanelNote.ID) -> Bool {
        limits[id] != nil
    }

    func takesPress(on id: PanelNote.ID) -> Bool {
        shown?.id == id && isLive(id) && clock.now().timeIntervalSince(seen) >= Self.pause
    }

    func rewind() {
        if stack.index > 0 { stack.rewind() }
        see()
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
        guard let limit = limits.removeValue(forKey: id) else { return }
        limit.cancel()
        waits.removeValue(forKey: id)?.resume(returning: end)
        surface?.noteEnded(id)
    }

    func dropEnded() {
        var next = stack
        next.remove(Set(next.notes.map(\.id).filter { !isLive($0) }))
        take(next)
    }

    private func take(_ next: NoteStack) {
        guard next != stack else { return }
        if next.shown?.id != shown?.id { see() }
        guard let surface else { return stack = next }
        surface.turnNotes { stack = next }
    }
}
