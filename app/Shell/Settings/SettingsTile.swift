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
            .fill(color.gradient)
            .frame(width: side, height: side)
            .overlay(Image(systemName: symbol).font(SpotType.settingsTile(side: side)).foregroundStyle(SpotTheme.settingsTileInk))
    }
}
