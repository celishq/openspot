import CoreGraphics

/// The area of the screen that a window goes to. It counts from the top left, as the windows of the Mac do.
struct Area: Equatable {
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
    init(window: CGRect, in display: CGRect) {
        x = Span(start: (window.minX - display.minX) / display.width, length: window.width / display.width, isOwn: true)
        y = Span(start: (window.minY - display.minY) / display.height, length: window.height / display.height, isOwn: true)
    }

    func frame(in display: CGRect) -> CGRect {
        let across = x.points(from: display.minX, over: display.width), down = y.points(from: display.minY, over: display.height)
        return CGRect(x: across.start, y: down.start, width: across.length, height: down.length)
    }

    /// What the area is in words, such as `Left, 2/3 wide, full height`.
    var words: String {
        if x.isFull, y.isFull, !x.isOwn, !y.isOwn { return "Full screen" }
        let size = x.isOwn && y.isOwn ? "same size" : "\(Self.words(x, "wide", "width")), \(Self.words(y, "high", "height"))"
        let text = [place, size].compactMap { $0 }.joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    /// Where the area lies, such as `top left`.
    var place: String? {
        let across: [Span.Anchor: String] = [.start: "left", .middle: "center", .end: "right"]
        let down: [Span.Anchor: String] = [.start: "top", .middle: "middle", .end: "bottom"]
        if y.isFull { return across[x.anchor] }
        if x.isFull { return down[y.anchor] }
        guard let column = across[x.anchor], let row = down[y.anchor] else { return across[x.anchor] ?? down[y.anchor] }
        return x.anchor == .middle && y.anchor == .middle ? column : "\(row) \(column)"
    }

    private static func words(_ span: Span, _ side: String, _ noun: String) -> String {
        if span.isOwn { return "same \(noun)" }
        return span.isFull ? "full \(noun)" : "\(span.part) \(side)"
    }
}
