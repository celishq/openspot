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

    var contentCorner: NSPoint {
        let content = contentView.map { convertToScreen($0.convert($0.bounds, to: nil)) } ?? frame
        return NSPoint(x: content.minX, y: content.maxY)
    }

    var screenBounds: CGRect {
        let corner = contentCorner
        return screen.map { CGRect(x: $0.visibleFrame.minX - corner.x, y: corner.y - $0.visibleFrame.maxY, width: $0.visibleFrame.width, height: $0.visibleFrame.height) } ?? .infinite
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
