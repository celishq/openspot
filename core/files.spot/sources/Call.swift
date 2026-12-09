import Foundation

/// One call of Openspot: the word it runs, such as `show` or `paste`, and its `key=value` lines from stdin.
struct Call {
    let word: String
    private let lines: [String: [String]]

    init(word: String, text: String) {
        self.word = word
        var lines: [String: [String]] = [:]
        for line in text.split(separator: "\n") {
            guard let equals = line.firstIndex(of: "=") else { continue }
            lines[String(line[..<equals]), default: []].append(Self.unescaped(line[line.index(after: equals)...]))
        }
        self.lines = lines
    }

    /// Each value of a key, such as each folder of `setting.folders`, read as `input.<key>` when the key itself has none.
    func values(_ key: String) -> [String] {
        let values = lines[key] ?? lines["input.\(key)"] ?? []
        return values.flatMap { $0.split(separator: "\n").map(String.init) }
    }

    /// The first value of a key, or nil when it has none or an empty one.
    func value(_ key: String) -> String? {
        let value = (lines[key] ?? lines["input.\(key)"])?.first
        return value?.isEmpty == false ? value : nil
    }

    private static func unescaped(_ text: Substring) -> String {
        var result = ""
        var escaping = false
        for character in text {
            if escaping {
                result.append(character == "n" ? "\n" : character == "r" ? "\r" : character)
                escaping = false
            } else if character == "\\" {
                escaping = true
            } else {
                result.append(character)
            }
        }
        return result
    }
}
