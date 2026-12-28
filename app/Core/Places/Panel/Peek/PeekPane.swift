import Foundation
import Observation

@MainActor
@Observable
public final class PeekPane {
    enum Phase {
        case closed
        case growing
        case open
        case grown
    }

    public internal(set) var peek: Peek?
    public internal(set) var rect: CGRect?
    public internal(set) var source: CGRect?
    @ObservationIgnored var phase = Phase.closed {
        didSet {
            let open = phase == .open || phase == .grown
            if open != isOpen { isOpen = open }
            if (phase == .grown) != isGrown { isGrown = phase == .grown }
        }
    }
    public private(set) var isOpen = false
    public private(set) var isGrown = false
    var isPeeking = false
    @ObservationIgnored var openedFor: String?
    public internal(set) var isPaused = false
    @ObservationIgnored var read: [Peek.Look] = []
    public internal(set) var scroll: CGFloat = 0
    @ObservationIgnored var content: CGFloat = 0

    func scroll(by distance: CGFloat) {
        let end = max(0, content - (rect?.height ?? content))
        let next = min(max(scroll + distance, 0), end)
        if next != scroll { scroll = next }
    }

    public func measure(beyond room: CGFloat) {
        content = (rect?.height ?? 0) + room
        scroll(by: 0)
    }

    nonisolated deinit {}
}
