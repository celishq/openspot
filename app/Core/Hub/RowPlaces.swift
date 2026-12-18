import CoreGraphics

@MainActor
enum RowPlaces {
    case hidden
    case tiles(TileLayout, origin: CGPoint, bounds: CGRect?)
    case outline(HubOutline, rows: HubListRows)

    func frame(of id: String) -> CGRect? {
        switch self {
        case .hidden:
            return nil
        case .tiles(let grid, let origin, let bounds):
            guard let frame = grid.frame(of: id)?.offsetBy(dx: origin.x, dy: origin.y), bounds.map(frame.intersects) ?? true else { return nil }
            return frame
        case .outline(let outline, let rows):
            return outline.index(of: id, in: rows.count()).flatMap(rows.frame)
        }
    }

    func id(at point: CGPoint) -> String? {
        switch self {
        case .hidden:
            nil
        case .tiles(let grid, let origin, _):
            grid.tile(at: CGPoint(x: point.x - origin.x, y: point.y - origin.y))
        case .outline(let outline, let rows):
            rows.index(point).flatMap { outline.id(at: $0, in: rows.count()) }
        }
    }
}
