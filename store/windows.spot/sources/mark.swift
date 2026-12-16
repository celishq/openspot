import AppKit

/// The tint and the dashed edge on the window that the board moves.
final class Mark {
    private let window: NSWindow

    init(frame: CGRect) {
        let edge = CAShapeLayer()
        let room = CGRect(origin: .zero, size: frame.size)
        edge.frame = room
        edge.path = CGPath(roundedRect: room.insetBy(dx: 1, dy: 1), cornerWidth: min(16, room.width / 2 - 1), cornerHeight: min(16, room.height / 2 - 1), transform: nil)
        edge.fillColor = NSColor.controlAccentColor.withAlphaComponent(0.14).cgColor
        edge.strokeColor = NSColor.controlAccentColor.withAlphaComponent(0.8).cgColor
        edge.lineWidth = 2
        edge.lineDashPattern = [7, 5]
        window = Veil(frame: frame, layer: edge)
    }

    func show() { window.orderFrontRegardless() }
    func hide() { window.orderOut(nil) }
}
