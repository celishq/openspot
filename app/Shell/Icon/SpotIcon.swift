import OpenspotCore
import SwiftUI

struct SpotIcon: View {
    let spot: Spot
    let side: CGFloat

    var body: some View {
        if case .file(let path)? = spot.fileIcon, path.hasSuffix(".app") {
            AppIcon(path: path, side: side)
        } else if case .logo(let logo)? = spot.fileIcon {
            LogoTile(logo: logo, side: side)
        } else if let icon = spot.fileIcon {
            SpotItemIcon(icon: icon, glyph: nil, symbol: nil, size: side)
                .frame(width: side, height: side)
        } else if let glyph = spot.glyph {
            SpotRoundShape(radius: side * SpotTokens.pageTileCorner)
                .fill(LinearGradient(colors: [SpotTheme.settingsSpot(spot.id, symbol: spot.symbol)], startPoint: .top, endPoint: .bottom))
                .frame(width: side, height: side)
                .overlay(Text(glyph).font(SpotType.pageGlyph(side: side)))
                .modifier(IconTileLight(side: side))
        } else {
            IconTile(symbol: spot.symbol, color: SpotTheme.settingsSpot(spot.id, symbol: spot.symbol), side: side)
        }
    }
}
