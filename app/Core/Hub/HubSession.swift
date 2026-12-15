import Foundation
import Observation

@MainActor
@Observable
public final class HubSession {
    public private(set) var lifted: String?
    public private(set) var signers: String?
    public let flash = HubFlash()
    public internal(set) var showsHideDrop = false
    public internal(set) var arrivals: [SpotArrival] = []
    public internal(set) var slotOffer: SlotOffer?
    var isPanelPointed = false
    public internal(set) var pointedSlot: PanelCell?
    public internal(set) var pointedPlace: PointedPlace?
    @ObservationIgnored var pointedLook: ListedTheme?
    @ObservationIgnored let follow: Delay
    @ObservationIgnored let pointer: PlacePointer
    @ObservationIgnored var menuRow: CGRect?
    @ObservationIgnored var menuPointer: CGPoint?
    @ObservationIgnored var hasListFocus = false

    init(clock: RunClock = RunClock()) {
        follow = Delay(clock: clock)
        pointer = PlacePointer(clock: clock)
    }

    func lift(_ id: String?) {
        if id != lifted { lifted = id }
    }

    func showSigners(_ id: String?) {
        if id != signers { signers = id }
    }

    func end() {
        follow.cancel()
        pointer.end()
    }
}
