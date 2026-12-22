import Foundation

extension Manifest {
    static func add(author account: String, named name: String, in folder: URL) throws {
        try change(in: folder) { lines in
            let line = "\(name) = \(ConfigDocument.Value.string(account).text)"
            if let heading = lines.firstIndex(where: isAuthorsHeading) {
                lines.insert(line, at: heading + 1)
            } else {
                while lines.last?.isEmpty == true { lines.removeLast() }
                lines += ["", "[\(authorsKey)]", line, ""]
            }
        }
    }

    static func remove(author account: String, in folder: URL) throws {
        try change(in: folder) { lines in
            guard let heading = lines.firstIndex(where: isAuthorsHeading) else { return }
            let end = lines[(heading + 1)...].firstIndex { $0.trimmingCharacters(in: .whitespaces).hasPrefix("[") } ?? lines.endIndex
            let kept = lines[(heading + 1)..<end].filter { !$0.contains(account) }
            let isEmpty = kept.allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty }
            lines.replaceSubrange(heading..<end, with: isEmpty ? [] : [lines[heading]] + kept)
            if isEmpty, heading == lines.endIndex {
                while lines.last?.isEmpty == true { lines.removeLast() }
                lines.append("")
            }
        }
    }

    private static func isAuthorsHeading(_ line: String) -> Bool {
        line.trimmingCharacters(in: .whitespaces).hasPrefix("[\(authorsKey)]")
    }

    private static func change(in folder: URL, _ work: (inout [String]) -> Void) throws {
        let file = folder.appendingPathComponent(fileName)
        var lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
        work(&lines)
        try Data(lines.joined(separator: "\n").utf8).write(to: file, options: .atomic)
    }
}
