import Foundation

/// Where sheets lie on a screen, in the Mac's coordinates, whose y goes up.
enum Spread {
    /// The top left corner for a new sheet: the first free place from the top right, down each column, then to the left.
    /// When the screen is full, it lies a step off the last sheet.
    static func place(for size: CGSize, on screen: CGRect, beside taken: [CGRect], gap: CGFloat = 24) -> CGPoint {
        var x = screen.maxX - gap - size.width
        while x >= screen.minX {
            var y = screen.maxY - gap
            while y - size.height >= screen.minY {
                let spot = CGRect(x: x, y: y - size.height, width: size.width, height: size.height)
                guard let hit = taken.first(where: { $0.insetBy(dx: -gap / 2, dy: -gap / 2).intersects(spot) }) else { return CGPoint(x: x, y: y) }
                y = min(hit.minY - gap, y - 1)
            }
            x -= size.width + gap
        }
        let last = taken.last ?? screen
        return kept(CGPoint(x: last.minX - gap, y: last.maxY - gap), size: size, on: [screen])
    }

    /// The paper of a sheet that grew, moved back onto its screen when it went past the foot or the right side.
    static func grown(_ paper: CGRect, from old: CGRect, in screen: CGRect) -> CGRect {
        var paper = paper
        if paper.height > old.height, paper.minY < screen.minY { paper.origin.y = min(screen.minY, screen.maxY - paper.height) }
        if paper.width > old.width, paper.maxX > screen.maxX { paper.origin.x = max(screen.maxX - paper.width, screen.minX) }
        return paper
    }

    /// The corner that keeps the whole sheet on one screen: the one the pointer is on or nearest to, or else the one its
    /// middle is. A sheet taller than the screen keeps its top.
    static func kept(_ corner: CGPoint, size: CGSize, on screens: [CGRect], by pointer: CGPoint? = nil) -> CGPoint {
        let held = pointer ?? CGPoint(x: corner.x + size.width / 2, y: corner.y - size.height / 2)
        guard let screen = screens.min(by: { distance(held, $0) < distance(held, $1) }) else { return corner }
        return CGPoint(x: max(min(corner.x, screen.maxX - size.width), screen.minX), y: min(max(corner.y, screen.minY + size.height), screen.maxY))
    }

    private static func distance(_ point: CGPoint, _ screen: CGRect) -> CGFloat {
        hypot(max(screen.minX - point.x, 0, point.x - screen.maxX), max(screen.minY - point.y, 0, point.y - screen.maxY))
    }
}
