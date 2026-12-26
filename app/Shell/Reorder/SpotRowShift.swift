import OpenspotCore
import SwiftUI

struct SpotRowShift: ViewModifier {
    let drag: SpotRowDrag<RowGroup.Line>
    let line: RowGroup.Line

    func body(content: Content) -> some View {
        let isHeld = drag.held == line
        let shift = isHeld ? 0 : drag.offset(of: line)
        content
            .spotShown(!isHeld)
            .visualEffect { effect, _ in effect.offset(y: shift) }
    }
}
