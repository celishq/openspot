import Foundation

struct CommandGists: Sendable {
    struct Gist: Equatable, Sendable {
        let page: String
        let text: String
    }

    struct Noun: Equatable, Sendable {
        let page: String
        let name: String
        let text: String
    }

    let verbs: [String: Gist]
    let nouns: [Noun]

    static let none = CommandGists(verbs: [:], nouns: [])

    init(verbs: [String: Gist], nouns: [Noun]) {
        self.verbs = verbs
        self.nouns = nouns
    }

    init(guide text: String) {
        var verbs: [String: Gist] = [:]
        var nouns: [Noun] = []
        var page = ""
        var isFenced = false
        var isNounTable = false
        for line in text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
            if line.hasPrefix("```") { isFenced.toggle() }
            guard !isFenced else { continue }
            if line.hasPrefix("# ") { page = String(line.dropFirst(2)) }
            if line.hasPrefix("| Noun ") {
                isNounTable = true
            } else if !line.hasPrefix("|") {
                isNounTable = false
            } else if isNounTable, let row = Self.nounRow(line) {
                nouns.append(Noun(page: page, name: row.name, text: row.text))
            }
            if let summary = Self.summary(line), verbs[summary.command] == nil {
                verbs[summary.command] = Gist(page: page, text: summary.text)
            }
        }
        self.init(verbs: verbs, nouns: nouns)
    }

    var pages: [String] {
        nouns.map(\.page).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    private static func nounRow(_ line: String) -> (name: String, text: String)? {
        let cells = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        guard cells.count == 2, cells[0].hasPrefix("`"), cells[0].hasSuffix("`") else { return nil }
        return (String(cells[0].dropFirst().dropLast()), cells[1])
    }

    private static func summary(_ line: String) -> (command: String, text: String)? {
        let head = "<summary><code>", tail = "</summary>", dash = "</code> — "
        guard line.hasPrefix(head), line.hasSuffix(tail), let split = line.range(of: dash) else { return nil }
        let command = String(line[line.index(line.startIndex, offsetBy: head.count)..<split.lowerBound])
        let text = String(line[split.upperBound..<line.index(line.endIndex, offsetBy: -tail.count)])
        return (command, text.replacingOccurrences(of: "<code>", with: "`").replacingOccurrences(of: "</code>", with: "`"))
    }
}
