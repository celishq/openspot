import SwiftUI

struct SpotFill<S: Shape>: ViewModifier {
    let isSolid: Bool
    let otherwise: SpotColor
    let shape: S

    func body(content: Content) -> some View {
        content
            .modifier(SpotInk())
            .background(isSolid ? SpotTheme.solid : otherwise, in: shape)
            .environment(\.spotIsOnSolid, isSolid)
    }
}

extension View {
    func spotFill(isSolid: Bool, otherwise: SpotColor = .clear, in shape: some Shape) -> some View {
        modifier(SpotFill(isSolid: isSolid, otherwise: otherwise, shape: shape))
    }
}
