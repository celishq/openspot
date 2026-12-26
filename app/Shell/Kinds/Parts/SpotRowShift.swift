import OpenspotCore
import SwiftUI

struct SpotRowShift: ViewModifier {
    let drag: SpotRowDrag
    let line: RowDrag.Line

    func body(content: Content) -> some View {
        content.modifier(SpotRowLift(isLifted: drag.run.map { line == .row($0) } == true, shift: drag.offset(of: line)))
    }
}
