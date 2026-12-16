import AppKit

/// The thin outline of the window that the board moves.
final class Mark {
    private let window: NSWindow

    init(frame: CGRect) {
        let edge = CAShapeLayer()
        let room = CGRect(origin: .zero, size: frame.size)
        edge.frame = room
        edge.path = CGPath(roundedRect: room.insetBy(dx: 1, dy: 1), cornerWidth: min(16, room.width / 2 - 1), cornerHeight: min(16, room.height / 2 - 1), transform: nil)
        edge.fillColor = nil
        edge.strokeColor = NSColor.controlAccentColor.withAlphaComponent(0.6).cgColor
        edge.lineWidth = 2
        window = Veil(frame: frame, layer: edge)
    }

    func show() { window.orderFrontRegardless() }
    func hide() { window.orderOut(nil) }
}
