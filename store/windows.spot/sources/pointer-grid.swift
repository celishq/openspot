import AppKit

/// The cells of the board, which the person hovers, presses and drags over. It draws nothing, and hands on the cells under
/// the pointer, or nil when the pointer leaves.
final class PointerGrid: NSView {
    var change: ((from: (Int, Int), to: (Int, Int))?, Bool) -> Void = { _, _ in }
    private let columns: Int
    private let rows: Int
    private var anchor: (Int, Int)?
    private var hover: (Int, Int)?

    init(frame: CGRect, columns: Int, rows: Int) {
        self.columns = columns
        self.rows = rows
        super.init(frame: frame)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    required init?(coder: NSCoder) { nil }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func cell(at event: NSEvent) -> (Int, Int) {
        let point = convert(event.locationInWindow, from: nil)
        let column = Int(point.x / (bounds.width + Look.cellGap) * CGFloat(columns)), row = Int(point.y / (bounds.height + Look.cellGap) * CGFloat(rows))
        return (min(max(column, 0), columns - 1), min(max(row, 0), rows - 1))
    }

    private func take(_ event: NSEvent, final: Bool = false) {
        let now = cell(at: event)
        guard final || hover.map({ $0 != now }) ?? true else { return }
        hover = now
        change((anchor ?? now, now), final)
    }

    override func mouseMoved(with event: NSEvent) {
        guard anchor == nil else { return }
        guard bounds.contains(convert(event.locationInWindow, from: nil)) else { return mouseExited(with: event) }
        take(event)
    }

    override func mouseExited(with event: NSEvent) {
        guard anchor == nil, hover != nil else { return }
        hover = nil
        change(nil, false)
    }

    override func mouseDown(with event: NSEvent) {
        hover = nil
        anchor = cell(at: event)
        take(event)
    }

    override func mouseDragged(with event: NSEvent) {
        if anchor != nil { take(event) }
    }

    override func mouseUp(with event: NSEvent) {
        if anchor != nil { take(event, final: true) }
    }
}
