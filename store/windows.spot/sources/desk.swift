import CoreGraphics

/// The displays, the window to place and the block chosen for it so far.
struct Desk {
    enum Act { case place, size, slide }
    enum Way: String { case left, right, up, down }

    let areas: [CGRect]
    let window: CGRect
    private(set) var display: Int
    var block: Block?

    init(areas: [CGRect], window: CGRect) {
        self.areas = areas
        self.window = window
        let centre = CGPoint(x: window.midX, y: window.midY)
        display = areas.firstIndex { $0.contains(centre) } ?? 0
    }

    var area: CGRect { areas[display] }
    var frame: CGRect? { block?.frame(in: area) }

    /// Takes one arrow. `place` moves the block, or takes the half on that side when there is none, `size` changes its
    /// length, and `slide` moves it at the window's own size. A move past the edge goes to the display beside it.
    mutating func press(_ act: Act, _ way: Way) {
        let forward = way == .right || way == .down
        let side: WritableKeyPath<Block, Span> = way == .left || way == .right ? \.x : \.y
        var next: Block
        switch act {
        case .place: next = block ?? Block(x: .full, y: .full)
        case .size: next = block ?? Block(window: window, in: area)
        case .slide: next = block.map(own) ?? Block(window: window, in: area)
        }
        if act == .size {
            next[keyPath: side] = next[keyPath: side].resized(forward: forward)
        } else if let moved = next[keyPath: side].moved(forward: forward) {
            next[keyPath: side] = moved
        } else if let beside = neighbour(way) {
            next = carried(next, from: area, to: areas[beside])
            next[keyPath: side] = next[keyPath: side].entering(forward: forward)
            display = beside
        }
        block = next
    }

    private func own(_ block: Block) -> Block {
        Block(
            x: block.x.isOwn ? block.x : block.x.with(length: window.width / area.width, isOwn: true),
            y: block.y.isOwn ? block.y : block.y.with(length: window.height / area.height, isOwn: true)
        )
    }

    private func carried(_ block: Block, from old: CGRect, to new: CGRect) -> Block {
        Block(
            x: block.x.isOwn ? block.x.with(length: block.x.length * old.width / new.width, isOwn: true) : block.x,
            y: block.y.isOwn ? block.y.with(length: block.y.length * old.height / new.height, isOwn: true) : block.y
        )
    }

    private func neighbour(_ way: Way) -> Int? {
        func distance(_ other: CGRect) -> CGFloat? {
            let across = way == .left || way == .right
            let shares = across ? other.minY < area.maxY && other.maxY > area.minY : other.minX < area.maxX && other.maxX > area.minX
            let gap = across ? other.midX - area.midX : other.midY - area.midY
            let ahead = way == .right || way == .down ? gap : -gap
            return shares && ahead > 0 ? ahead : nil
        }
        return areas.indices.compactMap { index in index == display ? nil : distance(areas[index]).map { (index, $0) } }
            .min { $0.1 < $1.1 }?.0
    }
}
