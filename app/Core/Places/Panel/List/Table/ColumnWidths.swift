import CoreGraphics

public struct ColumnWidths: Equatable, Sendable {
    private static let measuredCells = 8

    private var full: [String: CGFloat] = [:]

    mutating func widen(for columns: ListColumns, items: some Sequence<SpotItem>, measure: (String) -> CGFloat) {
        for column in columns.all {
            let title = columns.sort == nil ? column.title : "\(column.title) \(ListSort.downArrow)"
            let widest = (Self.longest(items.lazy.map { column.text(of: $0) }) + [title]).map { measure(String($0.map { $0.isASCII && $0.isNumber ? "0" : $0 })) }.max() ?? 0
            full[column.key] = max(full(of: column), widest)
        }
    }

    func table(of columns: ListColumns, in width: CGFloat) -> ListTable? {
        let room = width - 2 * SpotTokens.padding + SpotTokens.tableColumnGap
        var left = room
        let fit = Array(columns.all.prefix { column in
            left -= least(of: column) + SpotTokens.tableColumnGap
            return left >= 0
        })
        guard !fit.isEmpty, fit.count >= min(SpotTokens.fewestColumns, columns.all.count) else { return nil }
        return ListTable(columns: fit, widths: spread(fit, over: room - SpotTokens.tableColumnGap * CGFloat(fit.count)))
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
        full[column.key] ?? 0
    }

    private func least(of column: ListColumn) -> CGFloat {
        column.isNumber ? full(of: column) : min(full(of: column), SpotTokens.leastColumn)
    }

    private func spread(_ columns: [ListColumn], over room: CGFloat) -> [CGFloat] {
        var fixed = columns.map { $0.isNumber ? full(of: $0) : nil }
        let shares = columns.map { min(full(of: $0), SpotTokens.mostColumn) }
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
