import Foundation

@MainActor
final class PlacePointer {
    private let pause: Delay
    private var entered: SpotPlace?

    init(clock: RunClock) {
        pause = Delay(clock: clock)
    }

    var isPending: Bool { pause.isPending }

    func enter(_ place: SpotPlace, shown: SpotPlace?, show: @escaping @MainActor (SpotPlace?) -> Void) {
        entered = place
        point(at: place.hasPreview ? place : nil, shown: shown, show: show)
    }

    func leave(_ place: SpotPlace, shown: SpotPlace?, show: @escaping @MainActor (SpotPlace?) -> Void) {
        guard entered == place else { return }
        entered = nil
        point(at: nil, shown: shown, show: show)
    }

    func end() {
        pause.cancel()
        entered = nil
    }

    private func point(at place: SpotPlace?, shown: SpotPlace?, show: @escaping @MainActor (SpotPlace?) -> Void) {
        guard place != shown else { return pause.cancel() }
        guard shown == nil || place == nil else {
            pause.cancel()
            return show(place)
        }
        pause.after(.seconds(MotionTokens.hoverIntent)) { show(place) }
    }
}
