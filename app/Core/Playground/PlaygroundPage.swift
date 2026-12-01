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

    static func blocks(guide: String) -> [PlaygroundPage] {
        var kinds: [(name: String, detail: String)] = []
        var frames: [String: String] = [:]
        var section = ""
        var heading = ""
        var fence: [String]?
        for line in guide.components(separatedBy: "\n") {
            if var lines = fence {
                if line == "```" {
                    if section == "A frame of each kind" { frames[heading] = lines.map { $0 + "\n" }.joined() }
                    fence = nil
                } else {
                    lines.append(line)
                    fence = lines
                }
            } else if line.hasPrefix("```") {
                fence = []
            } else if line.hasPrefix("## ") {
                section = String(line.dropFirst(3))
            } else if line.hasPrefix("### ") {
                heading = plain(String(line.dropFirst(4)))
            } else if section == "Kinds of block", line.hasPrefix("| `") {
                let cells = line.split(separator: "|").map { plain($0.trimmingCharacters(in: .whitespaces)) }
                guard cells.count == 3 else { continue }
                kinds.append((cells[0], cells[1] + " " + cells[2]))
            }
        }
        return kinds.map { PlaygroundPage(kind: .block, title: $0.name, detail: $0.detail, text: frames[$0.name] ?? "") }
    }

    static var examples: [PlaygroundPage] {
        SheetExamples.all.map { PlaygroundPage(kind: .example, title: $0.name, text: $0.text) }
    }

    private static func plain(_ text: String) -> String {
        text.replacingOccurrences(of: #"\[([^\]]*)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: "`", with: "")
    }
}
