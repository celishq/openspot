import Foundation

public struct PlaygroundPage: Hashable, Identifiable, Sendable {
    public let place: PlaygroundPlace
    public let detail: String
    public let keys: String
    public let text: String
    let words: String

    init(_ place: PlaygroundPlace, detail: String = "", keys: String = "", text: String) {
        self.place = place
        self.detail = detail
        self.keys = keys
        self.text = text
        words = "\(place.name) \(detail) \(keys)".folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    public var title: String {
        place.name
    }

    public var id: PlaygroundPlace {
        place
    }

    static func blocks(in guide: Guide) -> [PlaygroundPage] {
        let frames = guide.section(named: "a-frame-of-each-kind").map { GuideTopic.all(in: $0.text, level: "### ") } ?? []
        let rows = guide.section(named: "kinds-of-block").flatMap { Guide.tables(in: $0.text).first }?.dropFirst(2) ?? []
        return rows.compactMap { row in
            let cells = row.split(separator: "|").map { plain($0.trimmingCharacters(in: .whitespaces)) }
            guard cells.count == 3, row.contains("| `") else { return nil }
            let frame = frames.first { plain($0.title) == cells[0] }.map { fence(in: $0.text) } ?? ""
            return PlaygroundPage(PlaygroundPlace(.block, cells[0]), detail: cells[1], keys: cells[2], text: frame)
        }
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
