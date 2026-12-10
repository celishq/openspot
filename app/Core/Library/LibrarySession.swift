import Foundation
import Observation

@MainActor
@Observable
public final class LibrarySession {
    public private(set) var lifted: String?
    public private(set) var signers: String?
    public let light = LibraryLight()
    public let flash = LibraryFlash()
    public internal(set) var showsHideDrop = false
    public internal(set) var slotOffer: SlotOffer?
    public internal(set) var pointedSlot: PanelCell?
    @ObservationIgnored var pointedLook: ListedTheme?
    @ObservationIgnored let follow: Delay
    @ObservationIgnored var drag: LibraryDrag?
    @ObservationIgnored var menuRow: CGRect?
    @ObservationIgnored var menuPointer: CGPoint?
    @ObservationIgnored var pointedPlace: (spot: String, place: SpotPlace)?
    @ObservationIgnored var hasListFocus = false

    init(clock: RunClock = RunClock()) {
        follow = Delay(clock: clock)
    }

    func lift(_ id: String?) {
        if id != lifted { lifted = id }
    }

    func showSigners(_ id: String?) {
        if id != signers { signers = id }
    }

    func end() {
        follow.cancel()
    }
}
