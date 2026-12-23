import Foundation

/// One sheet on the desktop: its name, the day it was made, its to-dos and where it lies. Its last to-do is always blank,
/// so there is always a place to write.
struct Sheet: Codable, Identifiable, Equatable {
    var id = UUID()
    /// The person's name for it, or empty while its date names it.
    var title = ""
    var made: Date
    var todos: [Todo] = [Todo()]
    /// The top left corner of the paper on the screen, or nil before it first shows.
    var place: CGPoint?
    /// Its own look, or nil while it wears the one of Settings.
    var look: Look?
    /// The color the person gave it, or nil while it has the one of its look.
    var color: SheetColor?

    /// The names in the file, which sheets kept before still use.
    private enum CodingKeys: String, CodingKey { case id, title, made, todos = "lines", place, look, color }

    /// The words the person's language uses for a date, such as Tuesday, 22 December.
    static let locale = Locale(identifier: Locale.preferredLanguages.first ?? "en")

    /// The name it has until the person gives it one.
    func date(in locale: Locale = Sheet.locale) -> String {
        let words = made.formatted(Date.FormatStyle(locale: locale).weekday(.wide).day().month(.wide))
        return words.prefix(1).uppercased(with: locale) + words.dropFirst()
    }

    /// Its name on a look that shows the day and the month already.
    func weekday(in locale: Locale = Sheet.locale) -> String {
        let word = made.formatted(Date.FormatStyle(locale: locale).weekday(.wide))
        return word.prefix(1).uppercased(with: locale) + word.dropFirst()
    }

    /// The most letters a name takes, which fit on one line of each look.
    static let longestTitle = 24

    var written: [Todo] { todos.filter { !$0.isBlank } }
    var doneCount: Int { written.filter(\.done).count }
    var isEmpty: Bool { written.isEmpty && title.isEmpty }

    /// Gives it a name. A full name takes no more letters, and a longer one from before can still get shorter.
    mutating func rename(_ name: String) {
        let next = name.replacingOccurrences(of: "\n", with: " ")
        if next.count <= Self.longestTitle || next.count < title.count {
            title = next
        } else if title.count < Self.longestTitle {
            title = String(next.prefix(Self.longestTitle))
        }
    }

    /// Changes the text of a to-do. Pasted text of many lines becomes as many to-dos. Gives the one to write in next when
    /// it is another one.
    mutating func write(_ text: String, in id: UUID) -> UUID? {
        guard let index = todos.firstIndex(where: { $0.id == id }) else { return nil }
        guard text.contains(where: \.isNewline) else {
            todos[index].text = text
            closeWithBlank()
            return nil
        }
        let parts = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        todos[index].text = parts.first ?? ""
        let more = parts.dropFirst().map { Todo(text: $0) }
        todos.insert(contentsOf: more, at: index + 1)
        closeWithBlank()
        return more.last?.id
    }

    /// Return in a to-do: gives the to-do to write in next, which is new unless a blank one already follows.
    mutating func next(after id: UUID) -> UUID? {
        guard let index = todos.firstIndex(where: { $0.id == id }), !todos[index].isBlank else { return nil }
        if index + 1 < todos.count, todos[index + 1].isBlank { return todos[index + 1].id }
        let todo = Todo()
        todos.insert(todo, at: index + 1)
        return todo.id
    }

    /// Takes a to-do away, and gives the one to write in next: the to-do before it, or else the one after it.
    mutating func remove(_ id: UUID) -> UUID? {
        guard let index = todos.firstIndex(where: { $0.id == id }) else { return nil }
        todos.remove(at: index)
        closeWithBlank()
        return (todos[..<index].last ?? todos[index...].first)?.id
    }

    /// Ticks a to-do or takes its tick back, and says whether that tick finished the list.
    @discardableResult
    mutating func tick(_ id: UUID) -> Bool {
        guard let index = todos.firstIndex(where: { $0.id == id }), !todos[index].isBlank else { return false }
        todos[index].done.toggle()
        return todos[index].done && written.allSatisfy(\.done)
    }

    /// Drops the blank to-dos in the middle, once the person has left the sheet.
    mutating func tidy() {
        todos = todos.enumerated().filter { !$1.isBlank || $0 == todos.count - 1 }.map(\.element)
        closeWithBlank()
    }

    private mutating func closeWithBlank() {
        if todos.last.map({ $0.isBlank && !$0.done }) != true { todos.append(Todo()) }
    }
}
