import AppKit
import OpenspotCore

@MainActor
protocol FloatFrame: NSWindow {
    func show(at pointer: NSPoint, isDragging: Bool)
    func end()
}

extension FloatFrame {
    func move(to anchor: FloatAnchor) {
        if let origin = ScreenPlace(screens: ScreenPlace.Screen.all).origin(of: frame.size, at: anchor) { setFrameOrigin(origin) }
    }

    func grow(to size: CGSize) {
        guard size != frame.size else { return }
        var next = NSRect(x: frame.minX, y: frame.maxY - size.height, width: size.width, height: size.height)
        if let area = screen?.visibleFrame {
            if next.minY < area.minY { next.origin.y = area.minY }
            if isVisible, next.maxX > area.maxX { next.origin.x = max(area.minX, area.maxX - next.width) }
        }
        setFrame(next, display: true)
    }
}
