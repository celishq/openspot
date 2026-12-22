import Foundation

/// One sheet on the desktop: its name, the day it was made, its lines and where it lies. Its last line is always blank,
/// so there is always a place to write.
struct Note: Codable, Identifiable, Equatable {
    var id = UUID()
    /// The person's name for it, or empty while its date names it.
    var title = ""
    var made: Date
    var lines: [Line] = [Line()]
    /// The top left corner of the paper on the screen, or nil before it first shows.
    var place: CGPoint?

    /// The words the person's language uses for a date, such as Tuesday, 22 December.
    static let locale = Locale(identifier: Locale.preferredLanguages.first ?? "en")

    /// The name it has until the person gives it one.
    func date(in locale: Locale = Note.locale) -> String {
        let words = made.formatted(Date.FormatStyle(locale: locale).weekday(.wide).day().month(.wide))
        return words.prefix(1).uppercased(with: locale) + words.dropFirst()
    }

    /// Its name on a look that shows the day and the month already.
    func weekday(in locale: Locale = Note.locale) -> String {
        let word = made.formatted(Date.FormatStyle(locale: locale).weekday(.wide))
        return word.prefix(1).uppercased(with: locale) + word.dropFirst()
    }

    var written: [Line] { lines.filter { !$0.isBlank } }
    var doneCount: Int { written.filter(\.done).count }
    var isEmpty: Bool { written.isEmpty && title.isEmpty }

    /// Changes the text of a line. Pasted text of many lines becomes as many lines. Gives the line to write in next when
    /// it is another one.
    mutating func write(_ text: String, in id: UUID) -> UUID? {
        guard let index = lines.firstIndex(where: { $0.id == id }) else { return nil }
        guard text.contains(where: \.isNewline) else {
            lines[index].text = text
            closeWithBlank()
            return nil
        }
        let parts = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        lines[index].text = parts.first ?? ""
        let more = parts.dropFirst().map { Line(text: $0) }
        lines.insert(contentsOf: more, at: index + 1)
        closeWithBlank()
        return more.last?.id
    }

    /// Return in a line: gives the line to write in next, which is new unless a blank one already follows.
    mutating func next(after id: UUID) -> UUID? {
        guard let index = lines.firstIndex(where: { $0.id == id }), !lines[index].isBlank else { return nil }
        if index + 1 < lines.count, lines[index + 1].isBlank { return lines[index + 1].id }
        let line = Line()
        lines.insert(line, at: index + 1)
        return line.id
    }

    /// Takes a line away, and gives the one to write in next: the line before it, or else the one after it.
    mutating func remove(_ id: UUID) -> UUID? {
        guard let index = lines.firstIndex(where: { $0.id == id }) else { return nil }
        lines.remove(at: index)
        closeWithBlank()
        let open = lines[..<index].last { !$0.done } ?? lines[index...].first { !$0.done }
        return open?.id
    }

    /// Ticks a line or takes its tick back, and says whether that tick finished the list.
    @discardableResult
    mutating func tick(_ id: UUID) -> Bool {
        guard let index = lines.firstIndex(where: { $0.id == id }), !lines[index].isBlank else { return false }
        lines[index].done.toggle()
        return lines[index].done && written.allSatisfy(\.done)
    }

    /// Drops the blank lines in the middle, once the person has left the sheet.
    mutating func tidy() {
        lines = lines.enumerated().filter { !$1.isBlank || $0 == lines.count - 1 }.map(\.element)
        closeWithBlank()
    }

    private mutating func closeWithBlank() {
        if lines.last?.isBlank != true { lines.append(Line()) }
    }
}
