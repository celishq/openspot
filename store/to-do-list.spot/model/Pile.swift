import Foundation

/// The sheets on the desktop, as the disk keeps them.
struct Pile: Codable, Equatable {
    var notes: [Note] = []

    /// Reads the pile from a file, or gives an empty one when there is none. A file that no longer reads moves aside, so
    /// that the next save doesn't write over it.
    static func read(_ file: URL) -> Pile {
        guard let data = try? Data(contentsOf: file) else { return Pile() }
        if let pile = try? JSONDecoder().decode(Pile.self, from: data) { return pile }
        let aside = file.deletingPathExtension().appendingPathExtension("unread.json")
        try? FileManager.default.removeItem(at: aside)
        try? FileManager.default.moveItem(at: file, to: aside)
        return Pile()
    }

    func save(to file: URL) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: file, options: .atomic)
    }

    func holdsSheet(of day: Date, calendar: Calendar = .current) -> Bool {
        notes.contains { calendar.isDate($0.made, inSameDayAs: day) }
    }
}
