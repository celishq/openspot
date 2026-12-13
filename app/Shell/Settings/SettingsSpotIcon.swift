import OpenspotCore
import SwiftUI

struct SettingsSpotIcon: View {
    let spot: Spot
    let side: CGFloat

    var body: some View {
        if case .file(let path)? = spot.fileIcon, path.hasSuffix(".app") {
            SettingsAppIcon(path: path, side: side)
        } else if let icon = spot.fileIcon {
            SpotItemIcon(icon: icon, glyph: nil, symbol: nil, size: side)
                .frame(width: side, height: side)
        } else if let glyph = spot.glyph {
            SpotRoundShape(radius: side * SpotTokens.pageTileCorner)
                .fill(LinearGradient(colors: [SpotTheme.settingsSpot(spot.id, symbol: spot.symbol)], startPoint: .top, endPoint: .bottom))
                .frame(width: side, height: side)
                .overlay(Text(glyph).font(SpotType.pageGlyph(side: side)))
                .modifier(SettingsTileLight(side: side))
        } else {
            SettingsTile(symbol: spot.symbol, color: SpotTheme.settingsSpot(spot.id, symbol: spot.symbol), side: side)
        }
    }
}
