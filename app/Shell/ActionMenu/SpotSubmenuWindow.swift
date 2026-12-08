import AppKit
import OpenspotCore
import SwiftUI

final class SpotSubmenuWindow: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    private final class Content: NSHostingView<SpotSubmenuView> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    static func make(model: SpotsModel) -> SpotSubmenuWindow {
        let window = SpotSubmenuWindow(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isFloatingPanel = true
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        let content = Content(rootView: SpotSubmenuView(model: model))
        content.sizingOptions = []
        window.contentView = content
        return window
    }

    func show(_ rect: CGRect, from corner: NSPoint, over panel: NSWindow) {
        guard panel.isVisible else { return hide() }
        setFrame(NSRect(x: corner.x + rect.minX, y: corner.y - rect.maxY, width: rect.width, height: rect.height), display: false)
        take(SurfaceEdge(radius: SpotActionMenuView.radius))
        level = panel.level
        if parent !== panel {
            parent?.removeChildWindow(self)
            panel.addChildWindow(self, ordered: .above)
        }
        orderFront(nil)
    }

    func hide() {
        parent?.removeChildWindow(self)
        orderOut(nil)
    }
}
