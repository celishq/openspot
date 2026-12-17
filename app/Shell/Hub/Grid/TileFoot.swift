import AppKit

final class TileFoot: NSView {
    private weak var scroll: TileScroll?

    init(over scroll: TileScroll) {
        self.scroll = scroll
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let scroll, let superview, frame.contains(point) else { return nil }
        return scroll.hitTest(superview.convert(point, to: scroll.superview))
    }
}
