import Foundation

public struct OpenRows: Equatable, Sendable {
    public let freeCells: [PanelCell]
    private let layout: PanelLayout

    public init(in panel: PanelLayout, under cards: [SpotPlacement], for size: SpotSize = .small) {
        let foot = cards.map { $0.row + $0.size.rows }.max() ?? 0
        let count = min(max(SpotTokens.leastRows, foot + size.rows), panel.rows)
        self.init(PanelLayout(columns: panel.columns, rows: count), around: cards)
    }

    private init(_ layout: PanelLayout, around cards: [SpotPlacement]) {
        self.layout = layout
        freeCells = layout.freeCells(around: cards.filter { $0.row < layout.rows })
    }

    public func around(_ cards: [SpotPlacement]) -> OpenRows {
        OpenRows(layout, around: cards)
    }

    public var count: Int {
        layout.rows
    }

    public var height: CGFloat {
        layout.height
    }

    var bounds: CGRect {
        CGRect(x: 0, y: 0, width: layout.width, height: layout.height)
    }

    func cell(near point: CGPoint, for size: SpotSize) -> PanelCell {
        layout.cell(near: point, for: size)
    }
}
