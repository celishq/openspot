import OpenspotCore
import SwiftUI

struct SpotHeldRow<Row: View>: View {
    let drag: SpotRowDrag
    @ViewBuilder let row: (String) -> Row

    var body: some View {
        if let run = drag.run {
            row(run)
                .modifier(SpotRowLift(isLifted: true, shift: drag.top))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .transition(.identity)
        }
    }
}
