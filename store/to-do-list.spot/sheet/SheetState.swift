import Observation
import SwiftUI

/// One sheet as its window shows it. Each change goes to the desk, which saves it.
@MainActor @Observable
final class SheetState {
    private(set) var sheet: Sheet
    /// The line or the name that the person writes in.
    var focus: Focus? {
        didSet {
            guard focus != oldValue else { return }
            isLanded = focus == nil
            tries = 0
        }
    }
    /// Whether the caret has reached the focus.
    @ObservationIgnored private var isLanded = true
    @ObservationIgnored private var tries = 0
    /// The look from Settings, of each sheet with none of its own.
    var common: Look
    /// The tallest its paper may get, which is the height of its screen.
    var tallest: CGFloat = 900
    /// Tells the desk what the person did.
    @ObservationIgnored var tell: (SheetAct) -> Void = { _ in }

    enum Focus: Hashable { case title, todo(UUID) }

    init(sheet: Sheet, look: Look) {
        self.sheet = sheet
        common = look
    }

    /// The lines to show: the blank one at the end only while the person writes in it, or while the sheet holds nothing.
    var shown: [Todo] {
        guard let last = sheet.todos.last, last.isBlank, !sheet.written.isEmpty, focus != .todo(last.id) else { return sheet.todos }
        return sheet.todos.dropLast()
    }

    /// Hears where the caret went. SwiftUI drops the caret, or gives it to the name, when lines come or go as it moves. Says
    /// whether to send it to the focus again.
    func hear(_ caret: Focus?) -> Bool {
        if caret == focus {
            isLanded = true
            return false
        }
        if isLanded, caret != nil {
            focus = caret
            isLanded = true
            return false
        }
        tries += 1
        return tries <= 5
    }

    private func change(_ act: (inout Sheet) -> Void) {
        var next = sheet
        act(&next)
        guard next != sheet else { return }
        sheet = next
        tell(.changed)
    }

    func rename(_ title: String) { change { $0.rename(title) } }
    func move(to place: CGPoint) { change { $0.place = place } }
    func tidy() { change { $0.tidy() } }

    var look: Look { sheet.look ?? common }
    var color: SheetColor? { look.color(for: sheet.color) }
    func style(dark: Bool) -> Style { look.style(dark: dark, color: sheet.color) }

    /// Puts a look on this sheet alone, or for nil the one from Settings again.
    func wear(_ look: Look?) {
        let was = self.look
        change { $0.look = look }
        guard self.look != was else { return }
        if self.look.isPage, focus == .title { focus = nil }
        tell(.dressed)
    }

    func paint(_ color: SheetColor) { change { $0.color = color } }

    func write(_ text: String, in id: UUID) {
        var next: UUID?
        change { next = $0.write(text, in: id) }
        if let next { focus = .todo(next) }
    }

    /// Return: goes to the next line to write in, which is new unless a blank one follows. A field that ends by Return
    /// itself selects its words, which shows as a flash.
    func enter() {
        if case .todo(let id) = focus { enter(after: id) } else { writeAtEnd() }
    }

    func enter(after id: UUID) {
        var next: UUID?
        withAnimation(.snappy(duration: 0.2)) { change { next = $0.next(after: id) } }
        focus = .todo(next ?? id)
    }

    /// Takes a line away. A caret in it goes to the line before it.
    func remove(_ id: UUID) {
        let following = focus == .todo(id)
        var next: UUID?
        withAnimation(.smooth(duration: 0.25)) { change { next = $0.remove(id) } }
        if following, let next { focus = .todo(next) }
    }

    /// A tick draws itself, and leaves at once when the person takes it back. It ends the writing. A blank line takes the
    /// caret instead.
    func tick(_ id: UUID) {
        if sheet.todos.first(where: { $0.id == id })?.isBlank == true { return focus = .todo(id) }
        focus = nil
        var isFinished = false
        let isDone = sheet.todos.first { $0.id == id }?.done == true
        withAnimation(isDone ? nil : .smooth(duration: 0.3)) { change {
            isFinished = $0.tick(id)
            $0.tidy()
        } }
        if isFinished { tell(.finished) }
    }

    func writeAtEnd() { focus = sheet.todos.last.map { .todo($0.id) } }

    /// Moves to the line above or below the one in focus, and says whether there was one.
    func step(_ way: Int) -> Bool {
        let stops: [Focus] = (look.isPage ? [] : [.title]) + shown.map { .todo($0.id) }
        guard let focus, let index = stops.firstIndex(of: focus), stops.indices.contains(index + way) else { return false }
        self.focus = stops[index + way]
        return true
    }

    /// Backspace: takes the line in focus away when it is blank, and goes to the end of the one before it.
    func backspace() -> Bool {
        guard case .todo(let id) = focus, let todo = sheet.todos.first(where: { $0.id == id }), todo.text.isEmpty else { return false }
        if todo != sheet.todos.last {
            remove(id)
        } else if let before = sheet.todos.dropLast().last {
            focus = .todo(before.id)
        }
        return true
    }
}
