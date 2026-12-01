import Foundation

public enum StoreReadmeBlock: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public let marker: String
        public let depth: Int
        public let text: AttributedString
        let id: Int
    }

    case text(AttributedString)
    case list([Item])
    case quote(AttributedString)
    case code(String)
    case table([[AttributedString]])
    case media(path: String, caption: String)
    case rule

    private enum Open: Equatable {
        case none, text, list(Int), quote(Int), table(Int, row: Int)
    }

    public static func blocks(of markdown: String, in folder: URL, title: String?) -> [StoreReadmeBlock] {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .full)
        guard let parsed = try? AttributedString(markdown: markdown, options: options, baseURL: folder.appendingPathComponent(SpotReadme.name)) else { return [] }
        var blocks: [StoreReadmeBlock] = []
        var open = Open.none
        var isFirst = true
        for (intent, range) in parsed.runs[AttributeScopes.FoundationAttributes.PresentationIntentAttribute.self] {
            let piece = AttributedString(parsed[range])
            let kinds = intent?.components ?? []
            defer { isFirst = false }
            if kinds.contains(where: { $0.kind.isCode }) {
                var code = String(piece.characters)
                while code.hasSuffix("\n") { code.removeLast() }
                blocks.append(.code(code))
                open = .none
            } else if let table = kinds.first(where: { $0.kind.isTable }), let row = kinds.first(where: { $0.kind.isRow }) {
                let cell = inline(piece)
                if case .table(table.identity, let last) = open, case .table(var rows)? = blocks.popLast() {
                    if last == row.identity { rows[rows.count - 1].append(cell) } else { rows.append([cell]) }
                    blocks.append(.table(rows))
                } else {
                    blocks.append(.table([[cell]]))
                }
                open = .table(table.identity, row: row.identity)
            } else if let itemAt = kinds.firstIndex(where: { $0.kind.isItem }), let list = kinds.last(where: { $0.kind.isList }) {
                let item = kinds[itemAt]
                let isOrdered = kinds.indices.contains(itemAt + 1) && kinds[itemAt + 1].kind == .orderedList
                let marker = isOrdered ? "\(item.kind.ordinal)." : "•"
                let next = Item(marker: marker, depth: kinds.filter { $0.kind.isItem }.count - 1, text: inline(piece), id: item.identity)
                if open == .list(list.identity), case .list(var items)? = blocks.popLast() {
                    if let last = items.last, last.id == next.id {
                        items[items.count - 1] = Item(marker: last.marker, depth: last.depth, text: last.text + AttributedString("\n") + next.text, id: last.id)
                    } else {
                        items.append(next)
                    }
                    blocks.append(.list(items))
                } else {
                    blocks.append(.list([next]))
                }
                open = .list(list.identity)
            } else if let quote = kinds.first(where: { $0.kind == .blockQuote }) {
                if open == .quote(quote.identity), case .quote(let text)? = blocks.popLast() {
                    blocks.append(.quote(text + AttributedString("\n") + inline(piece)))
                } else {
                    blocks.append(.quote(inline(piece)))
                }
                open = .quote(quote.identity)
            } else if kinds.contains(where: { $0.kind == .thematicBreak }) {
                blocks.append(.rule)
                open = .none
            } else if let media = media(in: piece) {
                blocks += media
                open = .none
            } else {
                let level = kinds.first.flatMap { $0.kind.level }
                if isFirst, level == 1, let title, String(piece.characters) == title { continue }
                if open == .text, case .text(let text)? = blocks.popLast() {
                    blocks.append(.text(text + AttributedString(level == nil ? "\n\n" : "\n\n\n") + inline(piece)))
                } else {
                    blocks.append(.text(inline(piece)))
                }
                open = .text
            }
        }
        return blocks
    }

    private static func media(in piece: AttributedString) -> [StoreReadmeBlock]? {
        var found: [StoreReadmeBlock] = []
        for (url, range) in piece.runs[AttributeScopes.FoundationAttributes.ImageURLAttribute.self] {
            let words = String(piece[range].characters).replacingOccurrences(of: "\u{FFFC}", with: "")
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
    var isCode: Bool {
        if case .codeBlock = self { return true }
        return false
    }

    var isTable: Bool {
        if case .table = self { return true }
        return false
    }

    var isRow: Bool {
        switch self {
        case .tableHeaderRow, .tableRow: true
        default: false
        }
    }

    var isItem: Bool {
        if case .listItem = self { return true }
        return false
    }

    var isList: Bool {
        self == .orderedList || self == .unorderedList
    }

    var ordinal: Int {
        if case .listItem(let ordinal) = self { return ordinal }
        return 0
    }

    var level: Int? {
        if case .header(let level) = self { return level }
        return nil
    }
}
