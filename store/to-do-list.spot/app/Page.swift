import Observation
import SwiftUI

/// One sheet as its window shows it. Each change goes to the desk, which saves it.
@MainActor @Observable
final class Page {
    private(set) var note: Note
    /// The line or the name that the person writes in.
    var focus: Focus?
    /// The look of every sheet, from Settings.
    var look: Look
    /// The tallest its paper may get, which is the height of its screen.
    var tallest: CGFloat = 900
    /// Runs when a key moved the caret to another line.
    @ObservationIgnored var entered: () -> Void = {}
    /// Runs when a tick finishes the list.
    @ObservationIgnored var finished: () -> Void = {}
    @ObservationIgnored var changed: () -> Void = {}
    @ObservationIgnored var add: () -> Void = {}
    @ObservationIgnored var throwAway: () -> Void = {}

    enum Focus: Hashable { case title, line(UUID) }

    init(note: Note, look: Look) {
        self.note = note
        self.look = look
    }

    private func change(_ act: (inout Note) -> Void) {
        var next = note
        act(&next)
        guard next != note else { return }
        note = next
        changed()
    }

    func rename(_ title: String) { change { $0.title = title.replacingOccurrences(of: "\n", with: " ") } }
    func move(to place: CGPoint) { change { $0.place = place } }
    func tidy() { change { $0.tidy() } }

    func write(_ text: String, in id: UUID) {
        var next: UUID?
        change { next = $0.write(text, in: id) }
        if let next { focus = .line(next) }
    }

    func enter(after id: UUID) {
        var next: UUID?
        withAnimation(.snappy(duration: 0.2)) { change { next = $0.next(after: id) } }
        focus = .line(next ?? id)
    }

    func remove(_ id: UUID, following: Bool) {
        var next: UUID?
        withAnimation(.smooth(duration: 0.25)) { change { next = $0.remove(id) } }
        if following, let next { focus = .line(next) }
    }

    /// A tick draws itself, and leaves at once when the person takes it back.
    func tick(_ id: UUID) {
        var isFinished = false
        let isDone = note.lines.first { $0.id == id }?.done == true
        withAnimation(isDone ? nil : .smooth(duration: 0.3)) { change { isFinished = $0.tick(id) } }
        if isFinished { finished() }
    }

    func writeAtEnd() { focus = note.lines.last.map { .line($0.id) } }

    /// Moves to the open line above or below the one in focus, and says whether there was one.
    func step(_ way: Int) -> Bool {
        let stops: [Focus] = [.title] + note.lines.filter { !$0.done }.map { .line($0.id) }
        guard let focus, let index = stops.firstIndex(of: focus), stops.indices.contains(index + way) else { return false }
        self.focus = stops[index + way]
        return true
    }

    /// Backspace: takes the line in focus away when it is blank and not the only one.
    func backspace() -> Bool {
        guard case .line(let id) = focus, let line = note.lines.first(where: { $0.id == id }), line.text.isEmpty else { return false }
        guard line != note.lines.last else { return step(-1) }
        remove(id, following: true)
        return true
    }
}
