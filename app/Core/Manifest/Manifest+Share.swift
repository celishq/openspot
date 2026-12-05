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
        guard Manifest(folder: folder).id != nil, let text = try? String(contentsOf: file, encoding: .utf8) else { return }
        var isTop = true
        let lines = text.components(separatedBy: "\n").map { line -> String in
            if line.hasPrefix("[") { isTop = false }
            let key = line.split(separator: "=", maxSplits: 1).first?.trimmingCharacters(in: .whitespaces)
            return isTop && key == "id" && line.contains("=") ? "id = \(ConfigDocument.Value.string(id).text)" : line
        }
        try Data(lines.joined(separator: "\n").utf8).write(to: file, options: .atomic)
    }

    static func prepend(_ key: String, _ value: String, in folder: URL) throws {
        let file = folder.appendingPathComponent(fileName)
        let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        try Data("\(key) = \(ConfigDocument.Value.string(value).text)\n\(text)".utf8).write(to: file, options: .atomic)
    }
}
