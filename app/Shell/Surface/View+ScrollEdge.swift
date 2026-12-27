import SwiftUI

extension View {
    func spotSoftTop() -> some View {
        if #available(macOS 26.0, *) {
            return scrollEdgeEffectStyle(.soft, for: .top)
        }
        return self
    }

    func spotBar(edge: VerticalEdge, @ViewBuilder content: () -> some View) -> some View {
        if #available(macOS 26.0, *) {
            return safeAreaBar(edge: edge, content: content)
        }
        return safeAreaInset(edge: edge, spacing: 0) { content().background(.bar) }
    }
}
