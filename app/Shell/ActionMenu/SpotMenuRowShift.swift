import OpenspotCore
import SwiftUI

struct SpotMenuRowShift: ViewModifier {
    @Environment(\.spotSurfaceEdge) private var surface
    let drag: SpotMenuDrag
    let index: Int
    let showsHandle: Bool

    func body(content: Content) -> some View {
        let shift = drag.offset(of: index)
        let isHeld = drag.from == index
        let isLifted = showsHandle && isHeld
        let shape = SpotRoundShape(surface.inner())
        content
            .background { if isLifted { Color.clear.spotGlass(in: shape) } }
            .shadow(color: SpotTheme.liftShadowColor.opacity(isLifted ? SpotTheme.liftShadowStrength : 0), radius: SpotTheme.liftShadow, y: SpotTheme.liftShadowDrop)
            .visualEffect { effect, _ in effect.offset(y: shift) }
            .zIndex(isHeld ? 1 : 0)
            .pointerStyle(showsHandle ? (isHeld ? .grabActive : .grabIdle) : nil)
    }
}
