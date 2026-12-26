import Observation
import OpenspotCore
import SwiftUI

@MainActor
@Observable
final class SpotRowDrag {
    private(set) var run: String?
    private(set) var lift: CGFloat = 0
    private var value: RowDrag?
    @ObservationIgnored private var isLanding = false

    func follow(_ lift: CGFloat, start: () -> RowDrag?) {
        guard !isLanding, let next = (value ?? start())?.lifted(by: lift) else { return }
        if run != next.run { run = next.run }
        if self.lift != next.lift { self.lift = next.lift }
        if value == nil { value = next }
        if value?.place != next.place { withAnimation(SpotMotion.move) { value = next } }
    }

    func land(_ done: @escaping (RowMove) -> Void) {
        guard let value, !isLanding else { return }
        isLanding = true
        withAnimation(SpotMotion.move) { lift = value.rest } completion: { [self] in
            if let move = value.move { done(move) }
            self.value = nil
            run = nil
            lift = 0
            isLanding = false
        }
    }

    func offset(of line: RowDrag.Line) -> CGFloat {
        guard let run else { return 0 }
        return line == .row(run) ? lift : value?.offset(of: line) ?? 0
    }
}
