import Observation
import SwiftUI

/// One sheet as its window shows it. Each change goes to the desk, which saves it.
@MainActor @Observable
final class SheetState {
    private(set) var sheet: Sheet
    let caret = Caret()
    /// The look from Settings, of each sheet with none of its own.
    var common: Look
    /// The tallest its paper may get, which is the height of its screen.
    var tallest: CGFloat = 900
    /// Tells the desk what the person did.
    @ObservationIgnored var tell: (SheetAct) -> Void = { _ in }

    init(sheet: Sheet, look: Look) {
        self.sheet = sheet
        common = look
    }

    /// The to-dos to show: the blank one at the end only while the person writes in it, or while the sheet holds nothing.
    var shown: [Todo] {
        guard let last = sheet.todos.last, last.isBlank, !sheet.written.isEmpty, caret.focus != .todo(last.id) else { return sheet.todos }
        return sheet.todos.dropLast()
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
    private var takesName: Bool { style(dark: false).head.takesName }
    func style(dark: Bool) -> Style { look.style(dark: dark, color: sheet.color) }

    /// Puts a look on this sheet alone, or for nil the one from Settings again.
    func wear(_ look: Look?) {
        let was = self.look
        change { $0.look = look }
        guard self.look != was else { return }
        if !takesName, caret.focus == .title { caret.focus = nil }
        tell(.dressed)
    }

    func paint(_ color: SheetColor) { change { $0.color = color } }

    func write(_ text: String, in id: UUID) {
        var next: UUID?
        change { next = $0.write(text, in: id) }
        if let next { caret.focus = .todo(next) }
    }

    /// Return: goes to the next to-do to write in, which is new unless a blank one follows. A field that ends by Return
    /// itself selects its words, which shows as a flash.
    func enter() {
        if case .todo(let id) = caret.focus { enter(after: id) } else { writeAtEnd() }
    }

    func enter(after id: UUID) {
        var next: UUID?
        withAnimation(.snappy(duration: 0.2)) { change { next = $0.next(after: id) } }
        caret.focus = .todo(next ?? id)
    }

    /// Takes a to-do away. A caret in it goes to the to-do before it.
    func remove(_ id: UUID) {
        let following = caret.focus == .todo(id)
        var next: UUID?
        withAnimation(.smooth(duration: 0.25)) { change { next = $0.remove(id) } }
        if following, let next { caret.focus = .todo(next) }
    }

    /// A tick draws itself, and leaves at once when the person takes it back. It ends the writing. A blank to-do takes the
    /// caret instead.
    func tick(_ id: UUID) {
        if sheet.todos.first(where: { $0.id == id })?.isBlank == true { return caret.focus = .todo(id) }
        caret.focus = nil
        var isFinished = false
        let isDone = sheet.todos.first { $0.id == id }?.done == true
        withAnimation(isDone ? nil : .smooth(duration: 0.3)) { change {
            isFinished = $0.tick(id)
            $0.tidy()
        } }
        if isFinished { tell(.finished) }
    }

    func writeAtEnd() { caret.focus = sheet.todos.last.map { .todo($0.id) } }

    /// Moves to the to-do above or below the one the caret is in, and says whether there was one.
    func step(_ way: Int) -> Bool {
        let stops: [Caret.Focus] = (takesName ? [.title] : []) + shown.map { .todo($0.id) }
        guard let focus = caret.focus, let index = stops.firstIndex(of: focus), stops.indices.contains(index + way) else { return false }
        caret.focus = stops[index + way]
        return true
    }

    /// Backspace: takes the to-do the caret is in away when it is blank, and goes to the end of the one before it.
    func backspace() -> Bool {
        guard case .todo(let id) = caret.focus, let todo = sheet.todos.first(where: { $0.id == id }), todo.text.isEmpty else { return false }
        if todo != sheet.todos.last {
            remove(id)
        } else if let before = sheet.todos.dropLast().last {
            caret.focus = .todo(before.id)
        }
        return true
    }
}
