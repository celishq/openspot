import OpenspotCore
import SwiftUI

struct SettingsTileLight: ViewModifier {
    let side: CGFloat
    var isLit = true

    func body(content: Content) -> some View {
        let shape = SpotRoundShape(radius: side * SpotTokens.settingsTileCorner)
        content
            .overlay(
                RadialGradient(
                    stops: [
                        .init(color: SpotTheme.settingsTileLight, location: 0),
                        .init(color: .clear, location: SpotTokens.settingsTileLightEnd),
                        .init(color: SpotTheme.settingsTileShade, location: 1)
                    ],
                    center: .top, startRadius: 0, endRadius: side
                )
                .clipShape(shape)
                .allowsHitTesting(false)
                .opacity(isLit ? 1 : 0)
            )
            .overlay(shape.strokeBorder(SpotTheme.settingsTileRim, lineWidth: SpotTokens.settingsTileRim))
            .overlay(
                SpotRoundShape(radius: side * SpotTokens.settingsTileCorner + SpotTokens.settingsTileRim)
                    .strokeBorder(SpotTheme.settingsTileEdge, lineWidth: SpotTokens.settingsTileRim)
                    .padding(-SpotTokens.settingsTileRim)
            )
            .compositingGroup()
            .shadow(color: SpotTheme.settingsTileShadow, radius: SpotTokens.settingsTileShadowRadius, y: SpotTokens.settingsTileShadowDrop)
            .shadow(color: SpotTheme.settingsTileFarShadow, radius: SpotTokens.settingsTileFarShadowRadius, y: SpotTokens.settingsTileFarShadowDrop)
    }
}
