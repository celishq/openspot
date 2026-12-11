import AppKit

@MainActor final class PanelFlight: NSObject, CAAnimationDelegate {
    let isOpen: Bool
    let start: CFTimeInterval
    private var take = 0
    private var landed: ((PanelFlight) -> Void)?

    init(isOpen: Bool, start: CFTimeInterval, landed: @escaping (PanelFlight) -> Void) {
        self.isOpen = isOpen
        self.start = start
        self.landed = landed
    }

    func take(_ animation: CAAnimation) {
        take += 1
        animation.setValue(take, forKey: Self.takeKey)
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
            guard ended == take else { return }
            land()
        }
    }

    private nonisolated static let takeKey = "take"
}
