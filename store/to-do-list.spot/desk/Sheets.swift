import Foundation

/// The sheets on the desktop, as the disk keeps them.
struct Sheets: Codable, Equatable {
    var all: [Sheet] = []

    /// The name in the file, which sheets kept before still use.
    private enum CodingKeys: String, CodingKey { case all = "notes" }

    /// Reads the sheets from a file, or gives none when there is no file. A file that no longer reads moves aside, so
    /// that the next save doesn't write over it.
    static func read(_ file: URL) -> Sheets {
        guard let data = try? Data(contentsOf: file) else { return Sheets() }
        if let sheets = try? JSONDecoder().decode(Sheets.self, from: data) { return sheets }
        let aside = file.deletingPathExtension().appendingPathExtension("unread.json")
        try? FileManager.default.removeItem(at: aside)
        try? FileManager.default.moveItem(at: file, to: aside)
        return Sheets()
    }

    func save(to file: URL) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: file, options: .atomic)
    }

    func holdsSheet(of day: Date, calendar: Calendar = .current) -> Bool {
        all.contains { calendar.isDate($0.made, inSameDayAs: day) }
    }
}
