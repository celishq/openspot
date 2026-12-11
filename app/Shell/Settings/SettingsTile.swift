import OpenspotCore
import SwiftUI

struct SettingsTile: View {
    let symbol: String
    let color: Color
    let side: CGFloat

    init(symbol: String, color: Color, side: CGFloat) {
        self.symbol = symbol
        self.color = color
        self.side = side
    }

    init(access: MacAccess, side: CGFloat) {
        self.init(symbol: access.symbol, color: SpotTheme.settings(access), side: side)
    }

    init(use: SpotUse, access: MacAccess?, side: CGFloat) {
        self.init(symbol: use.symbol, color: access.map(SpotTheme.settings) ?? SpotTheme.settings(.general), side: side)
    }

    var body: some View {
        SpotRoundShape(radius: side * SpotTokens.settingsTileCorner)
            .fill(LinearGradient(colors: [color], startPoint: .top, endPoint: .bottom))
            .frame(width: side, height: side)
            .overlay(
                Image(systemName: symbol)
                    .resizable()
                    .scaledToFit()
                    .symbolVariant(.fill)
                    .fontWeight(SpotType.settingsTileWeight)
                    .frame(width: side * SpotType.settingsTileBox, height: side * SpotType.settingsTileBox)
                    .offset(SpotTokens.settingsTileNudge(of: symbol, box: side * SpotType.settingsTileBox))
                    .foregroundStyle(SpotTheme.settingsTileInk)
                    .shadow(color: SpotTheme.settingsTileGlyphShadow, radius: SpotTokens.settingsTileGlyphShadowRadius, y: SpotTokens.settingsTileGlyphShadowDrop)
            )
            .modifier(SettingsTileLight(side: side))
    }
}
