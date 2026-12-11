import AppKit
import OpenspotCore

extension SpotsPanel {
    func fly(isOpen: Bool, landed: @escaping @MainActor () -> Void) {
        guard let pane = dockPane else { return landed() }
        contentView?.layoutSubtreeIfNeeded()
        displayIfNeeded()
        let path = DockFlight(isOpen: isOpen, at: CACurrentMediaTime(), toward: pane, home: dockHome)
        flight = PanelFlight(path: path) { [weak self] flight in
            if self?.flight === flight { self?.flight = nil }
            landed()
        }
        addFlight()
        CATransaction.flush()
    }

    func retarget(toward pane: DockFrame) {
        guard let flight else { return }
        flight.path.retarget(toward: pane, home: dockHome, at: CACurrentMediaTime())
        addFlight()
    }

    func endFlight() {
        flight = nil
        hosting?.layer?.removeAnimation(forKey: Self.flightKey)
    }

    private func addFlight() {
        guard let flight else { return }
        guard flight.path.duration > 0, let view = hosting, let layer = view.layer else { return flight.land() }
        let poses = flight.path.poses(origin: CGPoint(x: place.left, y: place.top))
        let animation = SpotMotion.dock(through: poses.map { CATransform3DMakeAffineTransform(Self.move($0, of: view, around: layer.position)) }, duration: flight.path.duration)
        animation.beginTime = layer.convertTime(flight.path.start, from: nil)
        if flight.path.to == 1 {
            animation.fillMode = .forwards
            animation.isRemovedOnCompletion = false
        }
        flight.take(animation)
        layer.add(animation, forKey: Self.flightKey)
    }

    private static func move(_ pose: CGAffineTransform, of view: NSView, around anchor: CGPoint) -> CGAffineTransform {
        func moved(_ point: CGPoint) -> CGPoint {
            view.convert(view.convert(point, from: view.superview).applying(pose), to: view.superview)
        }
        let center = moved(anchor)
        let right = moved(CGPoint(x: anchor.x + 1, y: anchor.y))
        let down = moved(CGPoint(x: anchor.x, y: anchor.y + 1))
        return CGAffineTransform(a: right.x - center.x, b: right.y - center.y, c: down.x - center.x, d: down.y - center.y, tx: center.x - anchor.x, ty: center.y - anchor.y)
    }

    private static let flightKey = "dockFlight"
}
