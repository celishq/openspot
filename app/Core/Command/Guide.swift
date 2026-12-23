import Foundation

struct Guide: Sendable {
    let text: String
    let topics: [GuideTopic]
    let gists: CommandGists

    init(text: String) {
        gists = CommandGists(guide: text)
        let text = Self.unfolded(text).replacingOccurrences(of: #"\[([^\]\n]+)\]\(#([^)\s]+)\)"#, with: "$1 (`openspot guide $2`)", options: .regularExpression)
        self.text = text
        topics = GuideTopic.all(in: text)
    }

    private static func unfolded(_ text: String) -> String {
        var folded: (command: String, text: String)?
        var lines: [String] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) where line != "<details>" && line != "</details>" {
            if line.hasPrefix("<summary>"), line.hasSuffix("</summary>") {
                folded = CommandGists.summary(line)
                continue
            }
            lines.append(line)
            guard let gist = folded, line.hasPrefix("`openspot \(gist.command)") else { continue }
            lines += ["", gist.text]
            folded = nil
        }
        return lines.joined(separator: "\n")
    }

    func entry(of command: String) -> GuideTopic? {
        topics.lazy.flatMap(\.parts).first { $0.title == command }
    }

    func topic(_ name: String) -> GuideTopic? {
        let name = name.lowercased()
        guard let slash = name.firstIndex(of: "/") else { return topics.first { $0.slug == name || $0.title.lowercased() == name } }
        guard let page = topic(String(name[..<slash])) else { return nil }
        return page.parts.first { $0.slug == name } ?? row(anchored: String(name[name.index(after: slash)...]), in: page, address: name)
    }

    private func row(anchored anchor: String, in page: GuideTopic, address: String) -> GuideTopic? {
        let mark = "<a id=\"\(anchor)\"></a>"
        for table in Self.tables(in: page.text) where table.count > 2 {
            guard let row = table.dropFirst(2).first(where: { $0.contains(mark) }) else { continue }
            let text = (table.prefix(2) + [row.replacingOccurrences(of: mark, with: "")]).joined(separator: "\n") + "\nFrom `openspot guide \(page.slug)`.\n"
            return GuideTopic(slug: address, title: anchor, text: text)
        }
        return nil
    }

    var map: String {
        var groups: [(name: String, pages: [GuideTopic])] = [("Start", Array(topics.prefix(1)))]
        var listed = Set(groups[0].pages.map(\.slug))
        for line in (topics.first?.text ?? "").split(separator: "\n") {
            if line.hasPrefix("## ") {
                groups.append((String(line.dropFirst(3)), []))
                continue
            }
            for slug in Self.links(in: String(line)) where !listed.contains(slug) {
                guard let page = topic(slug) else { continue }
                listed.insert(slug)
                groups[groups.count - 1].pages.append(page)
            }
        }
        let rest = topics.filter { !listed.contains($0.slug) }
        groups.append(("More", rest))
        let rows = groups.filter { !$0.pages.isEmpty }.map { group in
            (group.name, group.pages.flatMap { page in
                ["\(page.slug)  \(Self.size(of: page))"] + (page.text.utf8.count > Self.long ? page.sections.map { "  \($0.slug)  \(Self.size(of: $0))" } : [])
            })
        }
        let body = rows.map { name, lines in "## \(name)\n\n" + lines.map { $0 + "\n" }.joined() }
        return "# The guide\n\nRun `openspot guide <address>` for one part: a page, a page/section, or the row of a key, a block, a class or a command. `openspot guide --find <words>` lists each part that holds the words.\n\n" + body.joined(separator: "\n")
    }

    private static let long = 6 * 1024

    private static func size(of part: GuideTopic) -> String {
        "\(max(1, (part.text.utf8.count + 512) / 1024)) KB"
    }

    private static func links(in line: String) -> [String] {
        line.components(separatedBy: "`openspot guide ").dropFirst().compactMap { rest in
            let slug = String(rest.prefix { $0 != "`" })
            return slug.contains("/") ? nil : slug
        }
    }

    func rows(naming word: String) -> String? {
        let word = Self.term(word)
        let blocks = topics.flatMap { $0.sections.isEmpty ? [$0] : $0.sections }.flatMap { part in
            Self.tables(in: part.text).compactMap { table -> String? in
                let rows = table.dropFirst(2).filter { Self.terms(of: $0).contains(word) }
                guard table.count > 2, !rows.isEmpty else { return nil }
                return (table.prefix(2) + rows).joined(separator: "\n") + "\nFrom `openspot guide \(part.slug)`.\n"
            }
        }
        return blocks.isEmpty ? nil : blocks.joined(separator: "\n")
    }

    func section(named word: String) -> GuideTopic? {
        let word = Self.term(word)
        return topics.flatMap(\.sections).first { $0.slug.split(separator: "/").last.map(String.init) == word }
    }

    private static func term(_ text: String) -> String {
        String(text.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]")).prefix { $0 != "=" })
    }

    private static func terms(of row: String) -> [String] {
        let cell = row.split(separator: "|", omittingEmptySubsequences: false).dropFirst().first.map(String.init) ?? ""
        return cell.split(separator: "`", omittingEmptySubsequences: false).enumerated().filter { $0.offset % 2 == 1 }.map { term(String($0.element)) }
    }

    static func tables(in text: String) -> [[String]] {
        var tables: [[String]] = []
        var table: [String] = []
        var isFenced = false
        for line in text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
            if line.hasPrefix("```") { isFenced.toggle() }
            if !isFenced, line.hasPrefix("|") {
                table.append(line)
            } else if !table.isEmpty {
                tables.append(table)
                table = []
            }
        }
        if !table.isEmpty { tables.append(table) }
        return tables
    }

    func find(_ words: [String]) -> [(address: String, line: String)] {
        let words = words.map { $0.lowercased() }
        let parts = topics.flatMap { topic in
            [GuideTopic(slug: topic.slug, title: topic.title, text: String(topic.text.components(separatedBy: "\n## ").first ?? topic.text))] + topic.sections
        }
        return parts.compactMap { part in
            let text = part.text.lowercased()
            guard let first = words.first, words.allSatisfy({ text.contains($0) }) else { return nil }
            let line = part.text.split(separator: "\n").first { $0.lowercased().contains(first) }.map { String($0.prefix(160)) } ?? ""
            return (part.slug, line)
        }
    }

    var addresses: [String] {
        topics.flatMap { [$0.slug] + $0.sections.map(\.slug) }
    }
}
