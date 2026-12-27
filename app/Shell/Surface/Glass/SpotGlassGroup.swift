import SwiftUI

struct SpotGlassGroup<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        if #available(macOS 26.0, *) {
            return GlassEffectContainer(spacing: 0) { content }
        }
        return content
    }
}
