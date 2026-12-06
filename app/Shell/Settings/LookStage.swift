import OpenspotCore
import SwiftUI

struct LookStage: View {
    let look: ListedTheme
    let spots: [LookSpot]
    let wallpaper: CGImage?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let swatch = colorScheme == .dark ? look.colours.dark : look.colours.light
        let shape = SpotRoundShape(radius: SpotTokens.pageTileRadius)
        let panel = LookPanel(swatch: swatch, glass: look.colours.glass, layout: look.layout, spots: spots)
        let size = panel.size
        Color.clear
            .frame(height: SpotTokens.settingsLookStage)
            .frame(maxWidth: .infinity)
            .background { SettingsThemeGround(look: look, wallpaper: wallpaper) }
            .overlay {
                GeometryReader { area in
                    let scale = min(area.size.width / size.width, area.size.height / size.height) * SpotTokens.settingsLookFill
                    panel
                        .scaleEffect(scale)
                        .frame(width: area.size.width, height: area.size.height)
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(SpotTheme.settingsStepFill), lineWidth: SpotTokens.settingsRim))
    }
}
