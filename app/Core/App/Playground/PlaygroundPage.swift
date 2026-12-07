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
        guard let page = guide.topics.first(where: { $0.sections.contains { $0.slug.hasSuffix("/each-kind-owns-its-keys") } }) else { return [] }
        let sections = page.sections
        let kinds = sections.first { $0.slug.hasSuffix("/each-kind-owns-its-keys") }.flatMap { section in
            Guide.tables(in: section.text).first { $0.first?.hasPrefix("| Kind") == true }
        }?.dropFirst(2) ?? []
        return kinds.compactMap { row in
            let cells = row.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            guard cells.count == 2, cells[0].hasPrefix("`"), let link = cells[0].components(separatedBy: "`openspot guide ").dropFirst().first else { return nil }
            let anchor = String(link.prefix { $0 != "`" }.split(separator: "/").last ?? "")
            let section = sections.first { $0.slug.hasSuffix("/" + anchor) }
            let keys = section.flatMap { Guide.tables(in: $0.text).first { $0.first?.hasPrefix("| Key") == true } }?.dropFirst(2).flatMap { key in
                (key.split(separator: "|").first.map(String.init) ?? "").split(separator: "`", omittingEmptySubsequences: false).enumerated().filter { $0.offset % 2 == 1 }.map { String($0.element) }
            } ?? []
            return PlaygroundPage(PlaygroundPlace(.block, plain(cells[0])), detail: plain(cells[1]), keys: keys.joined(separator: ", "), text: section.map { fence(in: $0.text) } ?? "")
        }
    }

    private static func fence(in text: String) -> String {
        let lines = text.components(separatedBy: "\n").drop { !$0.hasPrefix("```") }.dropFirst().prefix { $0 != "```" }
        return lines.map { $0 + "\n" }.joined()
    }

    private static func unlinked(_ text: String) -> String {
        text.replacingOccurrences(of: #" \(`openspot guide [^`]*`\)"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\[([^\]]*)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
    }

    private static func plain(_ text: String) -> String {
        unlinked(text).replacingOccurrences(of: "`", with: "")
    }
}
