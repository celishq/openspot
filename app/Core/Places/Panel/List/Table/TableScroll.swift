import CoreGraphics
import Observation

@MainActor
@Observable
public final class TableScroll {
    public private(set) var shift: CGFloat = 0
    public private(set) var hidesBefore = false
    public private(set) var hidesAfter = false
    @ObservationIgnored private var most: CGFloat = 0

    nonisolated init() {}

    public func take(overflow: CGFloat) {
        most = max(overflow, 0)
        place(at: shift)
    }

    @discardableResult
    public func move(by step: CGFloat) -> Bool {
        guard most > 0 else { return false }
        place(at: shift + step)
        return true
    }

    private func place(at next: CGFloat) {
        let next = min(max(next, 0), most)
        if next != shift { shift = next }
        if hidesBefore != (shift > 0) { hidesBefore = shift > 0 }
        if hidesAfter != (shift < most) { hidesAfter = shift < most }
    }
}
