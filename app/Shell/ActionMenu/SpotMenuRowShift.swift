import SwiftUI

struct SpotMenuRowShift: ViewModifier {
    let drag: SpotMenuDrag
    let index: Int

    func body(content: Content) -> some View {
        let shift = drag.offset(of: index)
        content
            .visualEffect { effect, _ in effect.offset(y: shift) }
            .zIndex(drag.from == index ? 1 : 0)
    }
}
