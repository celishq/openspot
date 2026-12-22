import SwiftUI

struct SpotFill<S: Shape>: ViewModifier {
    let isSolid: Bool
    let strength: Double
    let shape: S
    @Environment(\.spotIsOnSolid) private var isOnSolid

    func body(content: Content) -> some View {
        content
            .foregroundStyle(ink)
            .background(fill, in: shape)
            .environment(\.spotIsOnSolid, isSolid != isOnSolid)
    }

    private var ink: AnyShapeStyle {
        guard isSolid != isOnSolid else { return isSolid ? AnyShapeStyle(SpotTheme.solid) : SpotTheme.glassInk }
        return AnyShapeStyle(SpotTheme.onSolid)
    }

    private var fill: SpotColor {
        guard isSolid else { return SpotTheme.ink(onSolid: isOnSolid).opacity(strength) }
        return isOnSolid ? SpotTheme.onSolid : SpotTheme.solid
    }
}

extension View {
    func spotFill(isSolid: Bool, strength: Double = 0, in shape: some Shape) -> some View {
        modifier(SpotFill(isSolid: isSolid, strength: strength, shape: shape))
    }
}
