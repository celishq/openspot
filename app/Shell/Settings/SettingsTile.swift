import OpenspotCore
import SwiftUI

struct SettingsTile: View {
    let symbol: String
    let color: Color
    let side: CGFloat
    let picture: Icon?

    init(symbol: String, color: Color, side: CGFloat, picture: Icon? = nil) {
        self.symbol = symbol
        self.color = color
        self.side = side
        self.picture = picture
    }

    init(access: MacAccess, side: CGFloat) {
        self.init(symbol: access.symbol, color: SpotTheme.settings(access), side: side)
    }

    init(use: SpotUse, access: MacAccess?, side: CGFloat) {
        self.init(symbol: use.symbol, color: access.map(SpotTheme.settings) ?? SpotTheme.settings(.general), side: side)
    }

    var body: some View {
        SpotRoundShape(radius: side * SpotTokens.pageTileCorner)
            .fill(LinearGradient(colors: [color], startPoint: .top, endPoint: .bottom))
            .frame(width: side, height: side)
            .overlay {
                glyph.shadow(color: SpotTheme.settingsTileGlyphShadow, radius: SpotTokens.pageTileGlyphShadowRadius, y: SpotTokens.pageTileGlyphShadowDrop)
            }
            .modifier(SettingsTileLight(side: side))
    }

    @ViewBuilder
    private var glyph: some View {
        if let picture, picture.symbol == nil {
            SpotTheme.settingsTileInk
                .mask { SpotSharpIcon(picture: picture, size: (side * SpotType.pageTileBox).rounded()) }
        } else {
            Image(systemName: symbol)
                .resizable()
                .scaledToFit()
                .symbolVariant(.fill)
                .fontWeight(SpotType.pageTileWeight)
                .frame(width: side * SpotType.pageTileBox, height: side * SpotType.pageTileBox)
                .offset(SpotTokens.pageTileNudge(of: symbol, box: side * SpotType.pageTileBox))
                .foregroundStyle(SpotTheme.settingsTileInk)
        }
    }
}
