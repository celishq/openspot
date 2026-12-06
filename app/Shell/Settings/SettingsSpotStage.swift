import OpenspotCore
import SwiftUI

struct SettingsSpotStage: View {
    let entry: SpotsModel.Entry
    let look: ListedTheme?
    let model: SpotsModel
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let frame = CGSize(width: SpotTokens.width(columns: entry.size.columns), height: SpotTokens.height(rows: entry.size.rows))
        let scale = min(1, SpotTokens.settingsStageCard / frame.height)
        SpotCardView(entry: entry, size: entry.size, index: -1, isPressed: false, takesDrag: false, isDropTarget: false, model: model)
            .environment(\.spotIsShown, true)
            .allowsHitTesting(false)
            .scaleEffect(scale)
            .frame(width: frame.width * scale, height: frame.height * scale)
            .frame(maxWidth: .infinity)
            .frame(height: SpotTokens.settingsStageHeight)
            .background { ground }
            .clipShape(SpotRoundShape(radius: SpotTokens.pageTileRadius))
    }

    @ViewBuilder
    private var ground: some View {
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
