import AppKit
import OpenspotCore

@MainActor final class PanelFlight: NSObject, CAAnimationDelegate {
    let path: DockFlight
    private var landed: ((PanelFlight) -> Void)?

    init(path: DockFlight, landed: @escaping (PanelFlight) -> Void) {
        self.path = path
        self.landed = landed
    }

    func land() {
        guard let landed else { return }
        self.landed = nil
        landed(self)
    }

    nonisolated func animationDidStop(_ animation: CAAnimation, finished: Bool) {
        MainActor.assumeIsolated { land() }
    }
}
