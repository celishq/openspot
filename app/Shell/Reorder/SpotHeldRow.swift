import OpenspotCore
import SwiftUI

struct SpotHeldRow<Row: View>: View {
    let drag: SpotRowDrag<RowGroup.Line>
    @ViewBuilder let row: (String) -> Row

    var body: some View {
        if case .row(let run)? = drag.held {
            row(run)
                .modifier(SpotRowLift(isLifted: true, shift: drag.top))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .transition(.identity)
        }
    }
}
