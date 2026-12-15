import CoreGraphics
import OpenspotCore

struct HubTilePress {
    let start: CGPoint
    var dragged: String?
    private(set) var hasMoved = false

    init(start: CGPoint) {
        self.start = start
    }

    mutating func moves(to point: CGPoint) -> Bool {
        if hypot(point.x - start.x, point.y - start.y) >= SpotTokens.dragStart { hasMoved = true }
        return hasMoved
    }
}
