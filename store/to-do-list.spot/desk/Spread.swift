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

    /// The same corner, moved onto a screen when none holds enough of the sheet to take hold of it.
    static func kept(_ corner: CGPoint, size: CGSize, on screens: [CGRect]) -> CGPoint {
        let top = CGRect(x: corner.x, y: corner.y - 40, width: size.width, height: 40)
        if screens.contains(where: { $0.intersection(top).width >= 60 && $0.intersection(top).height >= 20 }) { return corner }
        guard let screen = screens.first else { return corner }
        return CGPoint(x: min(max(corner.x, screen.minX), screen.maxX - size.width), y: max(min(corner.y, screen.maxY), min(screen.minY + size.height, screen.maxY)))
    }
}
