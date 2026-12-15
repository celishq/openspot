import AppKit

final class HubListGroundView: NSView {
    override var isOpaque: Bool {
        true
    }

    override var wantsUpdateLayer: Bool {
        true
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func updateLayer() {
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        needsLayout = true
    }

    override func layout() {
        super.layout()
        sidebarGlass?.hideGlass()
    }

    private var sidebarGlass: NSGlassEffectView? {
        sequence(first: self as NSView, next: \.superview).lazy.compactMap { $0 as? NSGlassEffectView }.first
    }
}
