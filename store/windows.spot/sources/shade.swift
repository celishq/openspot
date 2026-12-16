import AppKit

/// The tinted area on the desktop that shows where the window goes. Its frames count from the top left of its display.
/// The area comes out of `origin`, the frame of the window that moves, when there is one.
final class Shade {
    private let window: NSWindow
    private let tint = CALayer()
    private let display: CGRect
    private let origin: CGRect?

    init(display: CGRect, origin: CGRect?) {
        self.display = display
        self.origin = origin?.offsetBy(dx: -display.minX, dy: -display.minY)
        tint.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.28).cgColor
        tint.borderColor = NSColor.controlAccentColor.withAlphaComponent(0.8).cgColor
        tint.borderWidth = 2
        tint.cornerRadius = 10
        tint.cornerCurve = .continuous
        tint.opacity = 0
        window = Veil(frame: display, layer: tint)
    }

    /// Moves the area here, and shows it the first time. Only the layer moves, so each step costs one composite.
    func show(_ next: Area?) {
        guard let next else {
            tint.opacity = 0
            return
        }
        let down = next.frame(in: CGRect(origin: .zero, size: display.size))
        let target = CGRect(x: down.minX, y: display.height - down.maxY, width: down.width, height: down.height)
        let isFirst = tint.opacity == 0
        CATransaction.begin()
        if isFirst {
            CATransaction.setDisableActions(true)
            tint.frame = origin ?? target
            CATransaction.commit()
            window.orderFrontRegardless()
            CATransaction.flush()
            CATransaction.begin()
        }
        CATransaction.setAnimationDuration(isFirst ? 0.25 : 0.14)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
        tint.opacity = 1
        tint.frame = target
        CATransaction.commit()
    }

    func hide() {
        window.orderOut(nil)
    }

    /// Fades the area out, then hides its window.
    func fade() {
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.15)
        CATransaction.setCompletionBlock { [window] in window.orderOut(nil) }
        tint.opacity = 0
        CATransaction.commit()
    }
}
