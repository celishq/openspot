import OpenspotCore
import SwiftUI

struct SpotRowShift: ViewModifier {
    let drag: SpotRowDrag
    let line: RowDrag.Line

    func body(content: Content) -> some View {
        let shift = drag.offset(of: line)
        content
            .opacity(drag.run.map { line == .row($0) } == true ? 0 : 1)
            .visualEffect { effect, _ in effect.offset(y: shift) }
    }
}
