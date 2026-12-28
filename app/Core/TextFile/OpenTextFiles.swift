import Foundation
import Observation

@MainActor
@Observable
public final class OpenTextFiles {
    private var files: [String: TextFile] = [:]

    init() {}

    nonisolated deinit {}

    public subscript(field: String) -> TextFile? {
        files[field]
    }

    public var isEmpty: Bool {
        files.isEmpty
    }

    func follow(_ parts: [SpotPart], opening file: (SpotPart, String) -> TextFile) {
        let fields = Dictionary(parts.compactMap { part in part.textFile.map { (part.id, (part, $0)) } }) { first, _ in first }
        for (id, open) in files where fields[id]?.1 != open.place.url.path {
            files[id] = nil
            Task { await open.leave() }
        }
        for (id, field) in fields {
            if let open = files[id] { open.look() } else { files[id] = file(field.0, field.1) }
        }
    }

    func saveAtQuit() {
        files.values.forEach { $0.saveAtQuit() }
    }
}
