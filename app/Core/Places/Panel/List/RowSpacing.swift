import CoreGraphics

public struct RowSpacing: Equatable, Sendable {
    public let row: CGFloat
    public let gap: CGFloat

    public static var list: RowSpacing { RowSpacing(row: SpotTokens.listRow, gap: SpotTokens.listRowGap) }
    public static var table: RowSpacing { RowSpacing(row: SpotTokens.tableRow, gap: SpotTokens.tableRowGap) }

    public var step: CGFloat {
        row + gap
    }
}
