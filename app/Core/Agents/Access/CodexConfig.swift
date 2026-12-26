import Foundation

struct CodexConfig: Equatable {
    private static let table = "sandbox_workspace_write"
    private static let key = "writable_roots"

    let url: URL
    let folder: URL

    init(home: URL, folder: URL) {
        url = home.appendingPathComponent(".codex/config.toml")
        self.folder = folder
    }

    private var word: String {
        ConfigDocument.Value.string(folder.path).text
    }

    func exists() -> Bool {
        FileManager.default.fileExists(atPath: url.deletingLastPathComponent().path)
    }

    func allows() -> Bool {
        lines(of: read()).contains { !Self.isComment($0) && ($0.contains(word) || $0.contains("'\(folder.path)'")) }
    }

    func allow() throws {
        guard !allows() else { return }
        let text = read()
        var lines = lines(of: text)
        if lines.contains(where: { Self.names("default_permissions", in: $0) }) || lines.contains(where: { Self.names(Self.table, in: $0) }) {
            throw SpotError.failed(1, "Openspot cannot change \(url.path), since it sets its permissions in a way of its own. Let Codex write to \(folder.path) there, then try again.")
        }
        guard let head = lines.firstIndex(where: Self.isTable) else {
            let start = text.isEmpty || text.hasSuffix("\n") ? text : text + "\n"
            return try write(start + (start.isEmpty ? "" : "\n") + "[\(Self.table)]\n\(Self.key) = [\(word)]\n")
        }
        if let row = Self.row(after: head, in: lines) {
            guard let open = lines[row].firstIndex(of: "[") else { throw SpotError.failed(1, "Openspot cannot read \(Self.key) in \(url.path). Fix it, then try again.") }
            let rest = lines[row][lines[row].index(after: open)...]
            lines[row] = lines[row][...open] + word + (rest.drop { $0 == " " }.hasPrefix("]") ? "" : ", ") + rest
        } else {
            lines.insert("\(Self.key) = [\(word)]", at: head + 1)
        }
        try write(lines.joined(separator: "\n"))
    }

    func forbid() throws {
        var lines = lines(of: read())
        guard let head = lines.firstIndex(where: Self.isTable), let row = Self.row(after: head, in: lines) else { return }
        guard let place = lines[row...].firstIndex(where: { !Self.isComment($0) && $0.contains(word) }), place < Self.end(after: head, in: lines) else { return }
        for form in [word + ", ", word + ",", word] {
            guard let range = lines[place].range(of: form) else { continue }
            lines[place].removeSubrange(range)
            break
        }
        if lines[row].filter({ $0 != " " }) == "\(Self.key)=[]" {
            lines.remove(at: row)
            let end = Self.end(after: head, in: lines)
            if lines[(head + 1)..<end].allSatisfy({ $0.allSatisfy(\.isWhitespace) }) {
                lines.removeSubrange((head > 0 && lines[head - 1].isEmpty ? head - 1 : head)..<(end == lines.count ? end - 1 : end))
            }
        }
        try write(lines.joined(separator: "\n"))
    }

    private func read() -> String {
        (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    private func write(_ text: String) throws {
        let file = url.resolvingSymlinksInPath()
        let rights = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.posixPermissions] ?? 0o600
        try text.write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: rights], ofItemAtPath: file.path)
    }

    private func lines(of text: String) -> [String] {
        text.components(separatedBy: "\n")
    }

    private static func isComment(_ line: String) -> Bool {
        line.drop(while: \.isWhitespace).hasPrefix("#")
    }

    private static func isTable(_ line: String) -> Bool {
        line.prefix { $0 != "#" }.filter { !$0.isWhitespace } == "[\(table)]"
    }

    private static func names(_ key: String, in line: String) -> Bool {
        let bare = line.drop(while: \.isWhitespace)
        return bare.hasPrefix(key) && [" ", "=", ".", "\t"].contains(bare.dropFirst(key.count).prefix(1))
    }

    private static func end(after head: Int, in lines: [String]) -> Int {
        lines[(head + 1)...].firstIndex { $0.drop(while: \.isWhitespace).hasPrefix("[") } ?? lines.count
    }

    private static func row(after head: Int, in lines: [String]) -> Int? {
        lines[(head + 1)..<end(after: head, in: lines)].firstIndex { names(key, in: $0) }
    }
}
