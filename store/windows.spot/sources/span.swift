import CoreGraphics

/// The place of a area along one side of the screen's usable space, in parts of that side.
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

    /// The length as a part of the side, such as `2/3` or `65%`.
    var part: String {
        for whole in [2, 3, 4, 6] {
            let part = length * CGFloat(whole)
            if abs(part - part.rounded()) < 0.01 { return "\(Int(part.rounded()))/\(whole)" }
        }
        return "\(Int((length * 100).rounded()))%"
    }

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
