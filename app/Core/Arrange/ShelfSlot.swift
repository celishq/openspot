import Foundation

public struct ShelfSlot: Equatable, Sendable {
    public let side: ShelfSide
    public let cell: PanelCell

    public init(side: ShelfSide, cell: PanelCell) {
        self.side = side
        self.cell = cell
    }
}
