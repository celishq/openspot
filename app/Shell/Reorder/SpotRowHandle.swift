import OpenspotCore
import SwiftUI

struct SpotRowHandle: View {
    let drag: SpotRowDrag<RowGroup.Line>
    let run: String
    let isSelected: () -> Bool

    var body: some View {
        let isHeld = drag.held == .row(run)
        Image(systemName: "line.3.horizontal")
            .font(SpotType.detail)
            .modifier(SpotSecondaryText())
            .opacity(isHeld || isSelected() ? 1 : 0)
            .pointerStyle(isHeld ? .grabActive : .grabIdle)
            .accessibilityHidden(true)
    }
}
