import Foundation

@MainActor
final class HoverPointer<Place: Equatable & Sendable> {
    private let pause: Delay
    private var entered: Place?

    init(clock: RunClock) {
        pause = Delay(clock: clock)
    }

    var isPending: Bool { pause.isPending }

    func enter(_ place: Place, previews: Bool = true, shown: Place?, show: @escaping @MainActor (Place?) -> Void) {
        entered = place
        point(at: previews ? place : nil, shown: shown, show: show)
    }

    func leave(_ place: Place, shown: Place?, show: @escaping @MainActor (Place?) -> Void) {
        guard entered == place else { return }
        entered = nil
        point(at: nil, shown: shown, show: show)
    }

    func end() {
        pause.cancel()
        entered = nil
    }

    private func point(at place: Place?, shown: Place?, show: @escaping @MainActor (Place?) -> Void) {
        guard place != shown else { return pause.cancel() }
        guard shown == nil || place == nil else {
            pause.cancel()
            return show(place)
        }
        pause.after(.seconds(MotionTokens.hoverIntent)) { show(place) }
    }
}
