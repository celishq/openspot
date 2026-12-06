import OpenspotCore
import SwiftUI

struct SettingsThemeGround: View {
    let look: ListedTheme?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let look {
            let swatch = colorScheme == .dark ? look.colours.dark : look.colours.light
            ZStack {
                swatch.background.color
                if look.layout.backdrop.style != .blur { swatch.backdropTint.color }
                LinearGradient(colors: [swatch.accent.color.opacity(SpotTheme.settingsLookWall), .clear], startPoint: .top, endPoint: .bottom)
            }
        } else {
            Color.primary.opacity(SpotTheme.settingsQuietFill)
        }
    }
}
