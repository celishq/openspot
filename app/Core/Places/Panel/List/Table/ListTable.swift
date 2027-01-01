import CoreGraphics

public struct ListTable: Equatable, Sendable {
    public let columns: [ListColumn]
    public let widths: [CGFloat]
    public var gap = SpotTokens.tableColumnGap
    public var isTight = false
    public var isPinned = false
    public var overflow: CGFloat = 0
    var tall: [String: Int] = [:]

    public var scrolls: Bool {
        overflow > 0
    }

    public var middle: Range<Int> {
        scrolls ? 1..<columns.count - (isPinned ? 1 : 0) : 0..<columns.count
    }

    public var middleRoom: CGFloat {
        let all = middle.reduce(0) { $0 + widths[$1] } + gap * CGFloat(middle.count - 1)
        return all - overflow
    }

    public var titles: CGFloat {
        isTight ? SpotTokens.tableTightTitles : SpotTokens.tableTitles
    }

    public func holds(_ item: SpotItem) -> Bool {
        columns.contains { !$0.text(of: item).isEmpty }
    }

    public func isLead(_ index: Int) -> Bool {
        index < SpotTokens.leadColumns
    }

    public func height(of run: String) -> CGFloat {
        CGFloat(tall[run] ?? 1) * SpotTokens.tableLine
    }

    func row(of run: String) -> CGFloat {
        height(of: run) + 2 * SpotTokens.tableRowPadding
    }
}
