import CoreGraphics

/// The place of a block along one side of the screen's usable area, in parts of that side.
struct Span: Equatable {
    /// What the span sits on, which holds still while its length changes.
    enum Anchor { case start, middle, end, free }

    private static let near: CGFloat = 0.002
    static let lengths: [CGFloat] = [1 / 4, 1 / 3, 1 / 2, 2 / 3, 3 / 4, 1]
    static let full = Span(start: 0, length: 1)

    let start: CGFloat
    let length: CGFloat
    let anchor: Anchor
    /// Whether the length is the window's own, which keeps its points on another display.
    let isOwn: Bool

    init(start: CGFloat, length: CGFloat, isOwn: Bool = false) {
        self.length = min(length, 1)
        self.start = max(0, min(start, 1 - self.length))
        self.isOwn = isOwn && length <= 1
        if self.start <= Self.near {
            anchor = .start
        } else if self.start + self.length >= 1 - Self.near {
            anchor = .end
        } else {
            anchor = abs(self.start - (1 - self.length) / 2) <= Self.near ? .middle : .free
        }
    }

    private init(_ anchor: Anchor, length: CGFloat, start: CGFloat, isOwn: Bool) {
        self.length = min(length, 1)
        let room = 1 - self.length
        switch anchor {
        case .start: self.start = 0
        case .middle: self.start = room / 2
        case .end: self.start = room
        case .free: self.start = min(start, room)
        }
        self.anchor = anchor
        self.isOwn = isOwn && length <= 1
    }

    var isFull: Bool { length >= 1 - Self.near }

    /// The same anchor with another length.
    func with(length: CGFloat, isOwn: Bool = false) -> Span {
        Span(anchor, length: length, start: start, isOwn: isOwn)
    }

    /// The same length on an edge of another display.
    func entering(forward: Bool) -> Span {
        Span(forward ? .start : .end, length: length, start: 0, isOwn: isOwn)
    }

    /// The same length around the middle of a cell, with its start on a line of cells, or at the edge it would cross.
    func around(cell: Int, of count: Int) -> Span {
        let start = (CGFloat(cell) + 0.5) / CGFloat(count) - length / 2
        return Span(start: (start * CGFloat(count)).rounded() / CGFloat(count), length: length, isOwn: isOwn)
    }

    /// Whether a point of the side, in parts of it, lies in the span.
    func holds(_ point: CGFloat) -> Bool { point > start && point < start + length }

    /// Whether the span has this step of `lengths`.
    func isStep(_ step: CGFloat) -> Bool { !isOwn && abs(length - step) <= Self.near }

    /// The next of start, middle and end in a direction, or nil at the edge. A full span becomes the half on that side.
    func moved(forward: Bool) -> Span? {
        if isFull && !isOwn { return Span(forward ? .end : .start, length: 1 / 2, start: 0, isOwn: false) }
        let room = 1 - length
        let stops: [(Anchor, CGFloat)] = [(.start, 0), (.middle, room / 2), (.end, room)]
        let next = forward ? stops.first { $0.1 > start + Self.near } : stops.last { $0.1 < start - Self.near }
        return next.map { Span($0.0, length: length, start: 0, isOwn: isOwn) }
    }

    /// The next length, longer or shorter.
    func resized(grows: Bool) -> Span {
        let next = grows ? Self.lengths.first { $0 > length + Self.near } : Self.lengths.last { $0 < length - Self.near }
        return next.map { with(length: $0) } ?? self
    }

    /// The points of the span on a side that starts at `low`. Each edge is rounded from the start of the side.
    func points(from low: CGFloat, over size: CGFloat) -> (start: CGFloat, length: CGFloat) {
        let begin = (size * start).rounded()
        return (low + begin, isOwn ? (size * length).rounded() : (size * (start + length)).rounded() - begin)
    }
}

/// The block of the screen that a window goes to. It counts from the top left, as the windows of the Mac do.
struct Block: Equatable {
    var x: Span
    var y: Span

    init(x: Span, y: Span) {
        self.x = x
        self.y = y
    }

    /// The cells between two corners of a grid, either way round.
    init(columns: Int, rows: Int, from: (Int, Int), to: (Int, Int)) {
        func span(_ first: Int, _ last: Int, of count: Int) -> Span {
            let ends = [first, last].map { min(max($0, 0), count - 1) }.sorted()
            return Span(start: CGFloat(ends[0]) / CGFloat(count), length: CGFloat(ends[1] - ends[0] + 1) / CGFloat(count))
        }
        x = span(from.0, to.0, of: columns)
        y = span(from.1, to.1, of: rows)
    }

    /// The place and the size a window has now.
    init(window: CGRect, in area: CGRect) {
        x = Span(start: (window.minX - area.minX) / area.width, length: window.width / area.width, isOwn: true)
        y = Span(start: (window.minY - area.minY) / area.height, length: window.height / area.height, isOwn: true)
    }

    func frame(in area: CGRect) -> CGRect {
        let across = x.points(from: area.minX, over: area.width), down = y.points(from: area.minY, over: area.height)
        return CGRect(x: across.start, y: down.start, width: across.length, height: down.length)
    }

    /// What the block is in words, such as `Left, 2/3 wide, full height`.
    var words: String {
        if x.isFull, y.isFull, !x.isOwn, !y.isOwn { return "Full screen" }
        let size = x.isOwn && y.isOwn ? "same size" : "\(Self.words(x, "wide", "width")), \(Self.words(y, "high", "height"))"
        let text = [place, size].compactMap { $0 }.joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    private var place: String? {
        let across: [Span.Anchor: String] = [.start: "left", .middle: "center", .end: "right"]
        let down: [Span.Anchor: String] = [.start: "top", .middle: "middle", .end: "bottom"]
        if y.isFull { return across[x.anchor] }
        if x.isFull { return down[y.anchor] }
        guard let column = across[x.anchor], let row = down[y.anchor] else { return across[x.anchor] ?? down[y.anchor] }
        return x.anchor == .middle && y.anchor == .middle ? column : "\(row) \(column)"
    }

    private static func words(_ span: Span, _ side: String, _ noun: String) -> String {
        if span.isOwn { return "same \(noun)" }
        if span.isFull { return "full \(noun)" }
        for whole in [2, 3, 4, 6] {
            let part = span.length * CGFloat(whole)
            if abs(part - part.rounded()) < 0.01 { return "\(Int(part.rounded()))/\(whole) \(side)" }
        }
        return "\(Int((span.length * 100).rounded()))% \(side)"
    }
}
