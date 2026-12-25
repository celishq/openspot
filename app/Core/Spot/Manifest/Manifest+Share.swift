import Foundation

extension Manifest {
    public static func spotID(in folder: URL) throws -> String {
        if let id = Manifest(folder: folder).id { return id }
        let id = folder.deletingPathExtension().lastPathComponent
        try prepend("id", id, in: folder)
        return id
    }

    static func name(id: String, in folder: URL) throws {
        let file = folder.appendingPathComponent(fileName)
        guard let old = Manifest(folder: folder).id, old != id, let text = try? String(contentsOf: file, encoding: .utf8) else { return }
        try Data(Self.text(text, naming: id).utf8).write(to: file, options: .atomic)
    }

    static func text(_ text: String, naming id: String) -> String {
        var isTop = true
        let lines = text.components(separatedBy: "\n").map { line -> String in
            if line.hasPrefix("[") { isTop = false }
            let key = line.split(separator: "=", maxSplits: 1).first?.trimmingCharacters(in: .whitespaces)
            return isTop && key == "id" && line.contains("=") ? "id = \(ConfigDocument.Value.string(id).text)" : line
        }
        return lines.joined(separator: "\n")
    }

    static func prepend(_ key: String, _ value: String, in folder: URL) throws {
        let file = folder.appendingPathComponent(fileName)
        let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        try Data("\(key) = \(ConfigDocument.Value.string(value).text)\n\(text)".utf8).write(to: file, options: .atomic)
    }
}
