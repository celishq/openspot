import OpenspotCore
import SwiftUI

struct IconTile<Mark: View>: View {
    let color: Color
    let side: CGFloat
    let subject: AnyHashable?
    let mark: Mark

    init(color: Color, side: CGFloat, subject: AnyHashable? = nil, @ViewBuilder mark: () -> Mark) {
        self.color = color
        self.side = side
        self.subject = subject
        self.mark = mark()
    }

    var body: some View {
        if let subject {
            KeptIcon(subject: subject, side: side) { tile }
        } else {
            tile
        }
    }

    private var tile: some View {
        let shape = SpotRoundShape(radius: side * SpotTokens.pageTileCorner)
        return shape
            .fill(LinearGradient(colors: [color], startPoint: .top, endPoint: .bottom))
            .frame(width: side, height: side)
            .overlay { mark }
            .modifier(IconTileLight(side: side))
    }
}

extension IconTile where Mark == SymbolMark {
    init(symbol: String, color: Color, side: CGFloat) {
        self.init(color: color, side: side, subject: SymbolTile(symbol: symbol, color: color)) { SymbolMark(symbol: symbol, side: side) }
    }

    init(access: MacAccess, side: CGFloat) {
        self.init(symbol: access.symbol, color: SpotTheme.settings(access), side: side)
    }

    init(use: SpotUse, access: MacAccess?, side: CGFloat) {
        self.init(symbol: use.symbol, color: access.map(SpotTheme.settings) ?? SpotTheme.settings(.general), side: side)
    }
}

private struct SymbolTile: Hashable {
    let symbol: String
    let color: Color
}

extension View {
    func tileMarkShadow() -> some View {
        shadow(color: SpotTheme.settingsTileGlyphShadow, radius: SpotTokens.pageTileGlyphShadowRadius, y: SpotTokens.pageTileGlyphShadowDrop)
    }
}
