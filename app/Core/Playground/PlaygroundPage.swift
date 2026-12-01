import Foundation

public struct PlaygroundPage: Hashable, Identifiable, Sendable {
    public enum Kind: String, Sendable {
        case block, example, mine
    }

    public let kind: Kind
    public let title: String
    public let detail: String
    public let text: String
    let words: String

    init(kind: Kind, title: String, detail: String = "", text: String) {
        self.kind = kind
        self.title = title
        self.detail = detail
        self.text = text
        words = "\(title) \(detail)".folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    public var place: String {
        "\(kind.rawValue)/\(title)"
    }

    public var id: String {
        place
    }

    static func blocks(in guide: Guide) -> [PlaygroundPage] {
        let frames = guide.section(named: "a-frame-of-each-kind").map { GuideTopic.all(in: $0.text, level: "### ") } ?? []
        let rows = guide.section(named: "kinds-of-block").flatMap { Guide.tables(in: $0.text).first }?.dropFirst(2) ?? []
        return rows.compactMap { row in
            let cells = row.split(separator: "|").map { plain($0.trimmingCharacters(in: .whitespaces)) }
            guard cells.count == 3, row.contains("| `") else { return nil }
            let frame = frames.first { plain($0.title) == cells[0] }.map { fence(in: $0.text) } ?? ""
            return PlaygroundPage(kind: .block, title: cells[0], detail: cells[1] + " " + cells[2], text: frame)
        }
    }

    static var examples: [PlaygroundPage] {
        SheetExamples.all.map { PlaygroundPage(kind: .example, title: $0.name, text: $0.text) }
    }

    private static func fence(in text: String) -> String {
        let lines = text.components(separatedBy: "\n").drop { !$0.hasPrefix("```") }.dropFirst().prefix { $0 != "```" }
        return lines.map { $0 + "\n" }.joined()
    }

    private static func plain(_ text: String) -> String {
        text.replacingOccurrences(of: #" \(`openspot guide [^`]*`\)"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\[([^\]]*)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: "`", with: "")
    }
}
