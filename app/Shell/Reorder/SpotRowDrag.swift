import Observation
import OpenspotCore
import SwiftUI

@MainActor
@Observable
final class SpotRowDrag<Line: Hashable & Sendable> {
    private(set) var held: Line?
    private(set) var lift: CGFloat = 0
    private var value: RowDrag<Line>?
    @ObservationIgnored private var isLanding = false

    var top: CGFloat {
        (value?.top ?? 0) + lift
    }

    func follow(by lift: CGFloat, start: () -> RowDrag<Line>? = { nil }) {
        guard !isLanding, let next = (value ?? start())?.lifted(by: lift) else { return }
        if held != next.held { held = next.held }
        if self.lift != next.lift { self.lift = next.lift }
        if value == nil { value = next }
        if value?.place != next.place { withAnimation(SpotMotion.move) { value = next } }
    }

    func land(_ done: @escaping (RowDrag<Line>) -> Void) {
        guard let value, !isLanding else { return }
        isLanding = true
        withAnimation(SpotMotion.move) { lift = value.rest } completion: { [self] in
            Task { @MainActor in
                done(value)
                self.value = nil
                held = nil
                lift = 0
                isLanding = false
            }
        }
    }

    func offset(of line: Line) -> CGFloat {
        guard let held else { return 0 }
        return line == held ? lift : value?.offset(of: line) ?? 0
    }
}
