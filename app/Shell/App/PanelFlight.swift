import AppKit
import OpenspotCore

@MainActor final class PanelFlight: NSObject, CAAnimationDelegate {
    let from: Double
    let to: Double
    let duration: Double
    let start: CFTimeInterval
    private var take = 0
    private var landed: ((PanelFlight) -> Void)?

    init(from: Double, to: Double, start: CFTimeInterval, landed: @escaping (PanelFlight) -> Void) {
        self.from = from
        self.to = to
        self.duration = MotionTokens.dock * abs(to - from)
        self.start = start
        self.landed = landed
    }

    func progress(at time: CFTimeInterval) -> Double {
        guard duration > 0 else { return to }
        return from + (to - from) * DockTiming.progress(at: (time - start) / duration)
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
