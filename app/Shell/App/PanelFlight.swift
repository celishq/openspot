import AppKit
import OpenspotCore

@MainActor final class PanelFlight: NSObject, CAAnimationDelegate {
    var path: DockFlight
    private var landed: ((PanelFlight) -> Void)?

    init(path: DockFlight, landed: @escaping (PanelFlight) -> Void) {
        self.path = path
        self.landed = landed
    }

    func take(_ animation: CAAnimation) {
        animation.setValue(path.take, forKey: Self.takeKey)
        animation.delegate = self
    }

    func land() {
        guard let landed else { return }
        self.landed = nil
        landed(self)
    }

    nonisolated func animationDidStop(_ animation: CAAnimation, finished: Bool) {
        let ended = animation.value(forKey: Self.takeKey) as? Int
        MainActor.assumeIsolated {
            guard ended == path.take else { return }
            land()
        }
    }

    private nonisolated static let takeKey = "take"
}
