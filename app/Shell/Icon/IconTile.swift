import OpenspotCore
import SwiftUI

struct IconTile<Mark: View>: View {
    let color: Color
    let side: CGFloat
    @ViewBuilder let mark: Mark

    var body: some View {
        let shape = SpotRoundShape(radius: side * SpotTokens.pageTileCorner)
        shape
            .fill(LinearGradient(colors: [color], startPoint: .top, endPoint: .bottom))
            .frame(width: side, height: side)
            .overlay { mark }
            .modifier(IconTileLight(side: side))
    }
}

extension IconTile where Mark == SymbolMark {
    init(symbol: String, color: Color, side: CGFloat) {
        self.init(color: color, side: side) { SymbolMark(symbol: symbol, side: side) }
    }

    init(access: MacAccess, side: CGFloat) {
        self.init(symbol: access.symbol, color: SpotTheme.settings(access), side: side)
    }

    init(use: SpotUse, access: MacAccess?, side: CGFloat) {
        self.init(symbol: use.symbol, color: access.map(SpotTheme.settings) ?? SpotTheme.settings(.general), side: side)
    }
}

extension View {
    func tileMarkShadow() -> some View {
        shadow(color: SpotTheme.settingsTileGlyphShadow, radius: SpotTokens.pageTileGlyphShadowRadius, y: SpotTokens.pageTileGlyphShadowDrop)
    }
}
