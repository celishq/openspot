import Foundation
import Observation

@MainActor
@Observable
public final class AttachmentPane {
    typealias Arrival = (value: Thing, id: String, until: Date?)

    public internal(set) var stack = AttachmentStack() {
        didSet {
            let covers = stack.layout.spreadCount > AttachmentStack.pile
            if coversField != covers { coversField = covers }
        }
    }
    public private(set) var isHidden = false
    public private(set) var coversField = false
    @ObservationIgnored var isOpen = false
    @ObservationIgnored let spread = Delay()
    @ObservationIgnored let end: Delay
    @ObservationIgnored let pose: DueWatch
    @ObservationIgnored let showMotion = Delay()
    @ObservationIgnored var showLength: TimeInterval?
    @ObservationIgnored private(set) var held: [Arrival] = []

    init(clock: RunClock) {
        end = Delay(clock: clock)
        pose = DueWatch(clock: clock)
    }

    nonisolated deinit {}

    func hide(for query: String) {
        let next = stack.selected == nil && !query.isEmpty
        if isHidden != next { isHidden = next }
    }

    func hold(_ arrival: Arrival) {
        held.removeAll { $0.id == arrival.id }
        held.append(arrival)
    }

    func takeHeld() -> [Arrival] {
        defer { held = [] }
        return held
    }
}
