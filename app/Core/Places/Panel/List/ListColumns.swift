import CoreGraphics

public struct ListColumns: Equatable, Sendable {
    static let prefix = "column."
    static let numbersKey = "numbers"
    static let sortKey = "sort"
    private static let measuredCells = 8

    public let all: [ListColumn]
    public let sort: ListSort?
    private var widths: [String: CGFloat] = [:]

    init?(list: TextBlock) {
        let numbers = list.values(Self.numbersKey)
        all = list.fields.compactMap { field in
            guard field.key.hasPrefix(Self.prefix), field.key.count > Self.prefix.count, !field.value.isEmpty else { return nil }
            let key = String(field.key.dropFirst(Self.prefix.count))
            return ListColumn(key: key, title: field.value, isNumber: numbers.contains(key))
        }
        sort = list.fields.first { $0.key == Self.sortKey }.map { ListSort(text: $0.value) }
        if all.isEmpty { return nil }
    }

    public var amount: ListColumn? {
        all.first(where: \.isNumber)
    }

    func sorted(by key: String) -> ListSort {
        let startsDown = all.contains { $0.key == key && $0.isNumber }
        return ListSort(key: key, isDown: sort?.key == key ? sort?.isDown == false : startsDown)
    }

    mutating func widen(like other: ListColumns) {
        widths = other.widths
    }

    mutating func widen(for items: [SpotItem], measure: (String) -> CGFloat) {
        for column in all {
            var longest: [String] = []
            for item in items {
                let text = column.text(of: item)
                guard longest.count < Self.measuredCells || text.utf8.count > longest[longest.count - 1].utf8.count, !longest.contains(text) else { continue }
                let place = longest.firstIndex { $0.utf8.count < text.utf8.count } ?? longest.count
                longest.insert(text, at: place)
                if longest.count > Self.measuredCells { longest.removeLast() }
            }
            let title = sort == nil ? column.title : column.title + " ↓"
            let widest = (longest + [title]).map { measure(String($0.map { $0.isASCII && $0.isNumber ? "0" : $0 })) }.max() ?? 0
            widths[column.key] = max(widths[column.key] ?? 0, widest.rounded(.up) + SpotTokens.columnSlack)
        }
    }

    public func table(in width: CGFloat) -> ListTable? {
        let room = width - 2 * SpotTokens.padding + SpotTokens.tableColumnGap
        var left = room
        let fit = all.prefix { column in
            left -= least(of: column) + SpotTokens.tableColumnGap
            return left >= 0
        }
        guard !fit.isEmpty, fit.count >= min(SpotTokens.fewestColumns, all.count) else { return nil }
        return ListTable(columns: Array(fit), widths: spread(Array(fit), over: room - SpotTokens.tableColumnGap * CGFloat(fit.count)))
    }

    private func full(of column: ListColumn) -> CGFloat {
        widths[column.key] ?? 0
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
