import CoreGraphics

/// The displays, the window to place and the area chosen for it so far.
struct Desk {
    enum Act { case place, size, slide }
    enum Way: String { case left, right, up, down }

    let displays: [CGRect]
    let window: CGRect
    private(set) var index: Int
    /// The area that shows, which follows the pointer.
    private(set) var area: Area?
    /// The area of the last key, which shows again when the pointer leaves.
    private var chosen: Area?

    init(displays: [CGRect], window: CGRect) {
        self.displays = displays
        self.window = window
        let centre = CGPoint(x: window.midX, y: window.midY)
        index = displays.firstIndex { $0.contains(centre) } ?? 0
    }

    var display: CGRect { displays[index] }
    var frame: CGRect? { area?.frame(in: display) }

    /// Takes one arrow. `place` moves the area, or takes the half on that side when there is none, `size` changes its
    /// length, where a sideways arrow moves the side that is free and up always grows, and `slide` moves it at the window's own size. A move past the edge goes to the display beside it.
    mutating func press(_ act: Act, _ way: Way) {
        let forward = way == .right || way == .down
        let side: WritableKeyPath<Area, Span> = way == .left || way == .right ? \.x : \.y
        var next: Area
        switch act {
        case .place: next = area ?? Area(x: .full, y: .full)
        case .size: next = area ?? Area(window: window, in: display)
        case .slide: next = area.map(own) ?? Area(window: window, in: display)
        }
        if act == .size {
            next[keyPath: side] = next[keyPath: side].resized(grows: way == .up || way == (next.x.anchor == .end ? .left : .right))
        } else if let moved = next[keyPath: side].moved(forward: forward) {
            next[keyPath: side] = moved
        } else if let beside = neighbour(way) {
            next = carried(next, from: display, to: displays[beside])
            next[keyPath: side] = next[keyPath: side].entering(forward: forward)
            index = beside
        }
        take(next)
    }

    /// Shows the cells between two corners. One cell takes the chosen size around it, when there is one.
    mutating func point(from: (Int, Int), to: (Int, Int), columns: Int, rows: Int) {
        if from == to, let chosen {
            area = Area(x: chosen.x.around(cell: to.0, of: columns), y: chosen.y.around(cell: to.1, of: rows))
        } else {
            area = Area(columns: columns, rows: rows, from: from, to: to)
        }
    }

    /// Starts from an area, such as the one of a saved zone.
    mutating func start(from next: Area) {
        take(next)
    }

    mutating func leave() {
        area = chosen
    }

    private mutating func take(_ next: Area) {
        area = next
        chosen = next
    }

    private func own(_ area: Area) -> Area {
        Area(
            x: area.x.isOwn ? area.x : area.x.with(length: window.width / display.width, isOwn: true),
            y: area.y.isOwn ? area.y : area.y.with(length: window.height / display.height, isOwn: true)
        )
    }

    private func carried(_ area: Area, from old: CGRect, to new: CGRect) -> Area {
        Area(
            x: area.x.isOwn ? area.x.with(length: area.x.length * old.width / new.width, isOwn: true) : area.x,
            y: area.y.isOwn ? area.y.with(length: area.y.length * old.height / new.height, isOwn: true) : area.y
        )
    }

    private func neighbour(_ way: Way) -> Int? {
        func distance(_ other: CGRect) -> CGFloat? {
            let across = way == .left || way == .right
            let shares = across ? other.minY < display.maxY && other.maxY > display.minY : other.minX < display.maxX && other.maxX > display.minX
            let gap = across ? other.midX - display.midX : other.midY - display.midY
            let ahead = way == .right || way == .down ? gap : -gap
            return shares && ahead > 0 ? ahead : nil
        }
        return displays.indices.compactMap { other in other == index ? nil : distance(displays[other]).map { (other, $0) } }
            .min { $0.1 < $1.1 }?.0
    }
}
