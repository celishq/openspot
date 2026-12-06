import OpenspotCore
import SwiftUI

struct SettingsStage<Content: View>: View {
    let look: ListedTheme?
    let wallpaper: CGImage?
    let height: CGFloat
    @ViewBuilder let content: (CGSize) -> Content

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.pageTileRadius)
        Color.clear
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .background { SettingsThemeGround(look: look, wallpaper: wallpaper) }
            .overlay {
                GeometryReader { area in
                    content(area.size)
                        .frame(width: area.size.width, height: area.size.height)
                }
            }
            .clipShape(shape)
            .contentShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(SpotTheme.settingsStepFill), lineWidth: SpotTokens.settingsRim))
    }
}
