import Foundation

struct LibraryDrag: Equatable {
    let id: String
    let size: SpotSize
    let isStore: Bool
    var cell: PanelCell?
    private(set) var grab: CGPoint
    private(set) var scale: CGFloat = 1

    init(id: String, size: SpotSize, isStore: Bool) {
        self.id = id
        self.size = size
        self.isStore = isStore
        let full = CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
        grab = CGPoint(x: SpotTokens.cell / 2 / full.width, y: SpotTokens.cell / 2 / full.height)
    }

    mutating func hold(_ start: CGPoint, of fit: CardFit, at source: CGRect) {
        scale = fit.scale
        grab = CGPoint(x: min(max((start.x - source.minX) / source.width, 0), 1), y: min(max((start.y - source.minY) / source.height, 0), 1))
    }

    func corner(at point: CGPoint) -> CGPoint {
        CGPoint(x: point.x - grab.x * SpotTokens.width(columns: size.columns), y: point.y - grab.y * SpotTokens.height(rows: size.rows))
    }
}
