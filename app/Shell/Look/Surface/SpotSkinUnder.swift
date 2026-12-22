import OpenspotCore
import SwiftUI

struct SpotSkinUnder: ViewModifier {
    let skin: Skin?

    func body(content: Content) -> some View {
        if let skin { under(content, skin) } else { content }
    }

    @ViewBuilder
    private func under(_ content: Content, _ skin: Skin) -> some View {
        switch skin.material {
        case .liquid:
            if skin.flow > 0 {
                SpotSkinFlow(skin: skin) { phase in waved(content, skin, at: phase) }
            } else {
                waved(content, skin, at: 0)
            }
        case .soft:
            content.blur(radius: SpotTokens.skinUnderBlur).opacity(SpotTheme.skinUnderSoft)
        case .hard:
            content.opacity(SpotTheme.skinUnderHard)
        case .flat:
            content
        }
    }

    private func waved(_ content: Content, _ skin: Skin, at phase: Double) -> some View {
        content
            .distortionEffect(Shader(function: ShaderFunction(library: .default, name: "skinUnder"), arguments: [.float(phase), .float(skin[.waviness])]), maxSampleOffset: SpotTokens.skinUnderReach)
            .opacity(SpotTheme.skinUnderLiquid)
    }
}
