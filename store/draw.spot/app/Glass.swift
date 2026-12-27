import SwiftUI

extension View {
    /// System glass in a shape, or a frosted material with a thin rim on macOS 15, which has no glass.
    func glass(in shape: some Shape, interactive: Bool = false, shown: Bool = true) -> some View {
        if #available(macOS 26.0, *) {
            return glassEffect(shown ? .regular.interactive(interactive) : .identity, in: shape)
        }
        return background {
            shape.fill(.regularMaterial)
                .overlay { shape.stroke(.primary.opacity(0.1), lineWidth: 0.5) }
                .opacity(shown ? 1 : 0)
        }
    }
}
