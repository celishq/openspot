import OpenspotCore
import SwiftUI

struct SpotMenuRowShift: ViewModifier {
    let drag: SpotRowDrag<Int>
    let index: Int
    let showsHandle: Bool

    func body(content: Content) -> some View {
        let shift = drag.offset(of: index)
        let isHeld = drag.held == index
        content
            .modifier(SpotRowLift(isLifted: showsHandle && isHeld, shift: shift))
            .zIndex(isHeld ? 1 : 0)
            .pointerStyle(showsHandle ? (isHeld ? .grabActive : .grabIdle) : nil)
    }
}
