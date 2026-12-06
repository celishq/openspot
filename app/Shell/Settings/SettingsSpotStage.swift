import OpenspotCore
import SwiftUI

struct SettingsSpotStage: View {
    let entry: SpotsModel.Entry
    let look: ListedTheme?
    let wallpaper: CGImage?
    let model: SpotsModel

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
            .background { SettingsThemeGround(look: look, wallpaper: wallpaper) }
            .clipShape(SpotRoundShape(radius: SpotTokens.pageTileRadius))
    }
}
