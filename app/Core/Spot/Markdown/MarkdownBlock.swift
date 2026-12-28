import Foundation

public enum MarkdownBlock: Equatable, Sendable {
    public struct Paragraph: Equatable, Sendable {
        public let level: Int?
        public let text: AttributedString
    }

    public struct Item: Equatable, Sendable {
        public let marker: String
        public let depth: Int
        public let isDone: Bool?
        public let text: AttributedString

        init(marker: String, depth: Int, isDone: Bool? = nil, text: AttributedString) {
            self.marker = marker
            self.depth = depth
            self.isDone = isDone
            self.text = text
        }

        func adding(_ more: AttributedString) -> Item {
            Item(marker: marker, depth: depth, isDone: isDone, text: text + AttributedString("\n") + more)
        }
    }

    case text([Paragraph])
    case list([Item])
    case quote(AttributedString)
    case code(String)
    case table([[AttributedString]])
    case media(path: String, caption: String)
    case rule

    private typealias Leaf = (intent: PresentationIntent, text: AttributedString)

    static let limit = 16 << 10
    private static let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .full)
    private static let marks: [(words: String, isDone: Bool)] = [("[ ] ", false), ("[x] ", true), ("[X] ", true)]

    static func blocks(of markdown: String, in folder: URL) -> [MarkdownBlock] {
        (try? AttributedString(markdown: markdown, options: options, baseURL: folder.appendingPathComponent(Readme.name))).map(blocks(of:)) ?? []
    }

    static func blocks(typed markdown: String) -> [MarkdownBlock] {
        (try? AttributedString(markdown: start(of: markdown), options: options)).map { blocks(of: asTyped($0)) } ?? []
    }

    private static func start(of markdown: String) -> String {
        guard let end = markdown.index(markdown.startIndex, offsetBy: limit, limitedBy: markdown.endIndex), end < markdown.endIndex else { return markdown }
        let start = markdown[..<end]
        return String(start.lastIndex(of: "\n").map { start[..<$0] } ?? start)
    }

    private static func asTyped(_ parsed: AttributedString) -> AttributedString {
        var typed = parsed
        for run in parsed.runs.reversed() where run.imageURL != nil || run.inlinePresentationIntent?.contains(.softBreak) == true {
            var attributes = run.attributes
            attributes.imageURL = nil
            let words = String(parsed[run.range].characters)
            let shown = run.imageURL.map { words == "\u{FFFC}" ? $0.lastPathComponent : words } ?? "\n"
            typed.replaceSubrange(run.range, with: AttributedString(shown, attributes: attributes))
        }
        return typed
    }

    private static func blocks(of parsed: AttributedString) -> [MarkdownBlock] {
        var groups: [[Leaf]] = []
        for (intent, range) in parsed.runs[AttributeScopes.FoundationAttributes.PresentationIntentAttribute.self] {
            guard let intent else { continue }
            let leaf = (intent, AttributedString(parsed[range]))
            if let last = groups.last?.last, last.intent.components.last?.identity == intent.components.last?.identity {
                groups[groups.count - 1].append(leaf)
            } else {
                groups.append([leaf])
            }
        }
        return groups.reduce(into: []) { found, group in
            let next = blocks(of: group)
            if case .text(let paragraphs)? = next.first, next.count == 1, case .text(let before)? = found.last {
                found[found.count - 1] = .text(before + paragraphs)
            } else {
                found += next
            }
        }
    }

    private static func blocks(of group: [Leaf]) -> [MarkdownBlock] {
        guard let kind = group.first?.intent.components.last?.kind else { return [] }
        switch kind {
        case .codeBlock:
            var code = String(group.map { String($0.text.characters) }.joined())
            while code.hasSuffix("\n") { code.removeLast() }
            return [.code(code)]
        case .thematicBreak:
            return [.rule]
        case .header(let level):
            return [.text([Paragraph(level: level, text: inline(group.map(\.text).joined()))])]
        case .blockQuote:
            return [.quote(joined(group))]
        case .orderedList, .unorderedList:
            return [.list(items(of: group))]
        case .table:
            return [.table(rows(of: group))]
        default:
            let text = group.map(\.text).joined()
            return media(in: text) ?? [.text([Paragraph(level: nil, text: inline(text))])]
        }
    }

    private static func items(of group: [Leaf]) -> [Item] {
        var items: [(id: Int, item: Item)] = []
        for leaf in group {
            let kinds = leaf.intent.components
            guard let at = kinds.firstIndex(where: \.kind.isItem), case .listItem(let ordinal) = kinds[at].kind else { continue }
            let text = inline(leaf.text)
            if let last = items.last, last.id == kinds[at].identity {
                items[items.count - 1].item = last.item.adding(text)
                continue
            }
            let isOrdered = kinds.indices.contains(at + 1) && kinds[at + 1].kind == .orderedList
            let depth = kinds.filter(\.kind.isItem).count - 1
            let words = String(text.characters.prefix(4))
            let mark = marks.first { words == $0.words }
            let rest = mark == nil ? text : AttributedString(text[text.index(text.startIndex, offsetByCharacters: 4)...])
            items.append((kinds[at].identity, Item(marker: isOrdered ? "\(ordinal)." : "•", depth: depth, isDone: mark?.isDone, text: rest)))
        }
        return items.map(\.item)
    }

    private static func rows(of group: [Leaf]) -> [[AttributedString]] {
        var rows: [(id: Int, cells: [AttributedString])] = []
        for leaf in group {
            guard let row = leaf.intent.components.first(where: \.kind.isRow) else { continue }
            if rows.last?.id == row.identity {
                rows[rows.count - 1].cells.append(inline(leaf.text))
            } else {
                rows.append((row.identity, [inline(leaf.text)]))
            }
        }
        return rows.map(\.cells)
    }

    private static func joined(_ group: [Leaf]) -> AttributedString {
        var text = AttributedString()
        var last: Int?
        for leaf in group {
            if let last, last != leaf.intent.components.first?.identity { text += AttributedString("\n") }
            text += inline(leaf.text)
            last = leaf.intent.components.first?.identity
        }
        return text
    }

    private static func media(in text: AttributedString) -> [MarkdownBlock]? {
        var found: [MarkdownBlock] = []
        for (url, range) in text.runs[AttributeScopes.FoundationAttributes.ImageURLAttribute.self] {
            let words = String(text[range].characters).replacingOccurrences(of: "\u{FFFC}", with: "")
            guard let url else {
                guard words.allSatisfy(\.isWhitespace) else { return nil }
                continue
            }
            found.append(.media(path: url.isFileURL ? url.path : url.absoluteString, caption: words))
        }
        return found.isEmpty ? nil : found
    }

    private static func inline(_ piece: AttributedString) -> AttributedString {
        var shown = piece
        let code = shown.runs.filter { $0.inlinePresentationIntent?.contains(.code) == true }.map { ($0.range, $0.attributes) }
        for (range, attributes) in code.reversed() {
            let joined = String(shown[range].characters).replacingOccurrences(of: " ", with: "\u{00A0}").replacingOccurrences(of: "-", with: "-\u{2060}")
            shown.replaceSubrange(range, with: AttributedString(joined, attributes: attributes))
        }
        return shown
    }
}

private extension PresentationIntent.Kind {
    var isItem: Bool {
        if case .listItem = self { return true }
        return false
    }

    var isRow: Bool {
        switch self {
        case .tableHeaderRow, .tableRow: true
        default: false
        }
    }
}

private extension [AttributedString] {
    func joined() -> AttributedString {
        reduce(into: AttributedString()) { $0 += $1 }
    }
}
