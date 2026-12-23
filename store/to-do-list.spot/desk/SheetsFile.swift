import Foundation

/// The file that keeps the sheets.
@MainActor
final class SheetsFile {
    /// What the file holds, by the name that sheets kept before still use.
    private struct Content: Codable { var notes: [Sheet] }

    private let url: URL
    private var saving: DispatchWorkItem?

    init(_ url: URL) { self.url = url }

    /// Reads the sheets, or gives none when there is no file. A file that no longer reads moves aside, so that the next
    /// save doesn't write over it.
    func read() -> [Sheet] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        if let content = try? JSONDecoder().decode(Content.self, from: data) { return content.notes }
        let aside = url.deletingPathExtension().appendingPathExtension("unread.json")
        try? FileManager.default.removeItem(at: aside)
        try? FileManager.default.moveItem(at: url, to: aside)
        return []
    }

    func save(_ sheets: [Sheet]) {
        saving?.cancel()
        saving = nil
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(Content(notes: sheets)).write(to: url, options: .atomic)
        } catch {
            FileHandle.standardError.write(Data("To-Do List cannot save your sheets: \(error.localizedDescription)\n".utf8))
        }
    }

    /// Saves the sheets half a second after their last change.
    func saveSoon(_ sheets: [Sheet]) {
        saving?.cancel()
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.save(sheets) } }
        saving = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }
}
