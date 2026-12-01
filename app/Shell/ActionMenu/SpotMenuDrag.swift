import Observation
import OpenspotCore
import SwiftUI

@MainActor
@Observable
final class SpotMenuDrag {
    private(set) var from: Int?
    private(set) var to: Int?
    private(set) var lift: CGFloat = 0
    @ObservationIgnored private var value: MenuDrag?
    @ObservationIgnored private var isLanding = false

    func follow(_ next: MenuDrag) {
        guard !isLanding else { return }
        value = next
        if from != next.from { from = next.from }
        if lift != next.place { lift = next.place }
        if to != next.to { withAnimation(SpotMotion.move) { to = next.to } }
    }

    func land(_ done: @escaping (MenuDrag) -> Void) {
        guard let value, !isLanding else { return }
        isLanding = true
        withAnimation(SpotMotion.move) { lift = value.slot } completion: { [self] in
            done(value)
            self.value = nil
            from = nil
            to = nil
            lift = 0
            isLanding = false
        }
    }

    func offset(of index: Int) -> CGFloat {
        guard let from, let to else { return 0 }
        return index == from ? lift : MenuDrag.shift(of: index, from: from, to: to)
    }
}
