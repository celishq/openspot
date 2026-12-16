import Foundation
import Observation

@MainActor
@Observable
public final class HubSession {
    public private(set) var lifted: String?
    public private(set) var signedPage: StorePage?
    public let flash = HubFlash()
    public internal(set) var showsHideDrop = false
    public internal(set) var arrivals: [SpotArrival] = []
    public internal(set) var slotOffer: SlotOffer?
    var isPanelPointed = false
    public internal(set) var pointedSlot: PanelCell?
    public internal(set) var pointedPlace: PointedPlace?
    @ObservationIgnored var pointedLook: ListedTheme?
    @ObservationIgnored let follow: Delay
    @ObservationIgnored let pointer: HoverPointer<SpotPlace>
    @ObservationIgnored var menuRow: CGRect?
    @ObservationIgnored var menuPointer: CGPoint?
    @ObservationIgnored var hasListFocus = false

    init(clock: RunClock = RunClock()) {
        follow = Delay(clock: clock)
        pointer = HoverPointer(clock: clock)
    }

    func lift(_ id: String?) {
        if id != lifted { lifted = id }
    }

    func showSignedHistory(of page: StorePage?) {
        if page != signedPage { signedPage = page }
    }

    func end() {
        follow.cancel()
        pointer.end()
    }
}
