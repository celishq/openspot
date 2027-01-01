import CoreGraphics

public enum ListLook: Equatable, Sendable {
    case plain
    case table(ListTable)

    public var table: ListTable? {
        if case .table(let table) = self { table } else { nil }
    }

    public func row(of run: String) -> CGFloat {
        table?.row(of: run) ?? SpotTokens.listRow
    }

    public var gap: CGFloat {
        table == nil ? SpotTokens.listRowGap : SpotTokens.tableRowGap
    }

    public var step: CGFloat {
        (table == nil ? SpotTokens.listRow : SpotTokens.tableRow) + gap
    }

    public var takesDrags: Bool {
        table == nil
    }

    public func edges(of item: SpotItem, in group: RowGroup, full: SurfaceEdge) -> (top: SurfaceEdge, bottom: SurfaceEdge) {
        guard table != nil else { return (full, full) }
        let tight = SurfaceEdge(radius: SpotTokens.tableCorner)
        let ends = group.ends(of: item.run)
        return (ends.isFirst ? full : tight, ends.isLast ? full : tight)
    }
}
