import OpenspotCore
import SwiftUI

struct SpotRowLift: ViewModifier {
    @Environment(\.spotSurfaceEdge) private var surface
    let isLifted: Bool
    let shift: CGFloat

    func body(content: Content) -> some View {
        let shape = SpotRoundShape(surface.inner())
        content
            .background { if isLifted { Color.clear.spotGlass(in: shape) } }
            .shadow(color: SpotTheme.liftShadowColor.opacity(isLifted ? SpotTheme.liftShadowStrength : 0), radius: SpotTheme.liftShadow, y: SpotTheme.liftShadowDrop)
            .visualEffect { effect, _ in effect.offset(y: shift) }
    }
}
