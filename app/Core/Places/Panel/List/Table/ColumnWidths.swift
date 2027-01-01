import CoreGraphics

public struct ColumnWidths: Equatable, Sendable {
    private static let measuredCells = 8

    private var cells: [String: CGFloat] = [:]
    private var titles: [String: Title] = [:]
    private(set) var tall: [String: Int] = [:]

    private struct Title: Equatable, Sendable {
        let full: CGFloat
        let broken: CGFloat

        init(_ text: String, measure: (String) -> CGFloat) {
            let words = text.split(separator: " ")
            full = measure(text)
            broken = words.indices.map { at in
                max(measure(words[...at].joined(separator: " ")), measure(words[(at + 1)...].joined(separator: " ")))
            }.min() ?? 0
        }
    }

    mutating func widen(for columns: ListColumns, items: some Sequence<SpotItem>, measure: (String) -> CGFloat) {
        widen(for: columns, items: items, title: { measure($0) }, measure: measure)
    }

    mutating func widen(for columns: ListColumns, items: some Sequence<SpotItem>, title: (String) -> CGFloat, measure: (String) -> CGFloat) {
        for column in columns.all {
            titles[column.key] = Title(columns.sort == nil ? column.title : "\(column.title) \(ListSort.downArrow)", measure: title)
            let widest = Self.longest(items.lazy.flatMap { column.lines(of: $0) }).map { measure(String($0.map { $0.isASCII && $0.isNumber ? "0" : $0 })) }.max() ?? 0
            cells[column.key] = max(cells[column.key] ?? 0, widest)
        }
        for item in items {
            let counts = Dictionary(grouping: item.fields.lazy.map(\.key).filter { $0.hasPrefix(TextBlock.dataPrefix) }, by: \.self).values.map(\.count)
            if let most = counts.max(), most > 1 { tall[item.run] = most }
        }
    }

    func table(of columns: ListColumns, in width: CGFloat) -> ListTable? {
        let all = columns.all
        let room = width - 2 * SpotTokens.padding
        var left = room + SpotTokens.tableColumnGap
        let fits = all.prefix { column in
            left -= least(of: column) + SpotTokens.tableColumnGap
            return left >= 0
        }.count
        guard fits >= min(SpotTokens.fewestColumns, all.count) else { return nil }
        guard fits < all.count else {
            let gaps = SpotTokens.tableColumnGap * CGFloat(all.count - 1)
            return ListTable(columns: all, widths: spread(all, over: room - gaps), isPinned: columns.pinned != nil, tall: tall)
        }
        let tight = all.map(tight)
        let gaps = SpotTokens.tableTightGap * CGFloat(all.count - 1)
        let need = tight.reduce(0, +)
        let grown = max((room - gaps) / need, 1)
        return ListTable(columns: all, widths: tight.map { $0 * grown }, gap: SpotTokens.tableTightGap, isTight: true, isPinned: columns.pinned != nil, overflow: max(need + gaps - room, 0), tall: tall)
    }

    func width(of columns: ListColumns, outOf steps: [CGFloat]) -> CGFloat {
        let sides = 2 * SpotTokens.padding
        let roomy = columns.all.reduce(0) { $0 + wanted(by: $1) + SpotTokens.tableColumnGap } - SpotTokens.tableColumnGap + sides
        let close = columns.all.reduce(0) { $0 + tight($1) + SpotTokens.tableTightGap } - SpotTokens.tableTightGap + sides
        let most = steps.last ?? 0
        return steps.first { $0 >= (roomy <= most ? roomy : close) } ?? most
    }

    private static func longest(_ texts: some Sequence<String>) -> [String] {
        var longest: [String] = []
        for text in texts {
            guard longest.count < measuredCells || text.utf8.count > longest[longest.count - 1].utf8.count, !longest.contains(text) else { continue }
            longest.insert(text, at: longest.firstIndex { $0.utf8.count < text.utf8.count } ?? longest.count)
            if longest.count > measuredCells { longest.removeLast() }
        }
        return longest
    }

    private func full(of column: ListColumn) -> CGFloat {
        max(cells[column.key] ?? 0, titles[column.key]?.full ?? 0)
    }

    private func wanted(by column: ListColumn) -> CGFloat {
        column.isNumber ? full(of: column) : min(full(of: column), SpotTokens.mostColumn)
    }

    private func tight(_ column: ListColumn) -> CGFloat {
        let full = max(titles[column.key]?.broken ?? 0, ((cells[column.key] ?? 0) * SpotTokens.tableTightScale).rounded(.up))
        return column.isNumber ? full : min(full, SpotTokens.mostColumn)
    }

    private func least(of column: ListColumn) -> CGFloat {
        column.isNumber ? full(of: column) : min(full(of: column), SpotTokens.leastColumn)
    }

    private func spread(_ columns: [ListColumn], over room: CGFloat) -> [CGFloat] {
        var fixed = columns.map { $0.isNumber ? full(of: $0) : nil }
        let shares = columns.map(wanted)
        while true {
            let open = fixed.indices.filter { fixed[$0] == nil }
            let total = open.reduce(0) { $0 + shares[$1] }
            guard total > 0 else { return fixed.map { $0 ?? 0 } }
            let free = room - fixed.reduce(0) { $0 + ($1 ?? 0) }
            let tight = open.filter { free * shares[$0] / total < least(of: columns[$0]) }
            guard !tight.isEmpty else { return fixed.enumerated().map { $1 ?? free * shares[$0] / total } }
            for index in tight { fixed[index] = least(of: columns[index]) }
        }
    }
}
