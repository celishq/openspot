import Foundation

public struct SpotPlacement: Equatable, Sendable {
    public let index: Int
    public let row: Int
    public let column: Int
    public let size: SpotSize

    public init(index: Int, row: Int, column: Int, size: SpotSize) {
        self.index = index
        self.row = row
        self.column = column
        self.size = size
    }

    public var cell: PanelCell {
        PanelCell(row: row, column: column)
    }

    func moved(down rows: Int) -> SpotPlacement {
        SpotPlacement(index: index, row: row + rows, column: column, size: size)
    }

    func reindexed(_ next: Int) -> SpotPlacement {
        SpotPlacement(index: next, row: row, column: column, size: size)
    }

    public func direction(awayFrom open: SpotPlacement) -> (columns: Int, rows: Int) {
        if index == open.index { return (0, 0) }
        if row + size.rows <= open.row { return (0, -1) }
        if row >= open.row + open.size.rows { return (0, 1) }
        return (column < open.column ? -1 : 1, 0)
    }

    public var rect: CGRect {
        CGRect(
            x: CGFloat(column) * (SpotTokens.cell + SpotTokens.columnGap),
            y: CGFloat(row) * (SpotTokens.cell + SpotTokens.rowGap),
            width: SpotTokens.width(columns: size.columns),
            height: SpotTokens.height(rows: size.rows)
        )
    }

    public static func height(of placements: [SpotPlacement]) -> CGFloat {
        placements.map(\.rect.maxY).max() ?? 0
    }
}
