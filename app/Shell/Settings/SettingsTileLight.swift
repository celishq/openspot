import OpenspotCore
import SwiftUI

struct SettingsTileLight: ViewModifier {
    let side: CGFloat
    var isLit = true

    func body(content: Content) -> some View {
        let shape = SpotRoundShape(radius: side * SpotTokens.pageTileCorner)
        content
            .overlay(
                RadialGradient(
                    stops: [
                        .init(color: SpotTheme.settingsTileLight, location: 0),
                        .init(color: .clear, location: SpotTokens.pageTileLightEnd),
                        .init(color: SpotTheme.settingsTileShade, location: 1)
                    ],
                    center: .top, startRadius: 0, endRadius: side
                )
                .clipShape(shape)
                .allowsHitTesting(false)
                .spotShown(isLit)
            )
            .overlay(shape.strokeBorder(SpotTheme.settingsTileRim, lineWidth: SpotTokens.pageTileRim))
            .overlay(
                SpotRoundShape(radius: side * SpotTokens.pageTileCorner + SpotTokens.pageTileRim)
                    .strokeBorder(SpotTheme.settingsTileEdge, lineWidth: SpotTokens.pageTileRim)
                    .padding(-SpotTokens.pageTileRim)
            )
            .compositingGroup()
            .shadow(color: SpotTheme.settingsTileShadow, radius: SpotTokens.pageTileShadowRadius, y: SpotTokens.pageTileShadowDrop)
            .shadow(color: SpotTheme.settingsTileFarShadow, radius: SpotTokens.pageTileFarShadowRadius, y: SpotTokens.pageTileFarShadowDrop)
    }
}
