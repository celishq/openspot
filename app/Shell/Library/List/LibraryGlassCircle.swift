import OpenspotCore
import SwiftUI

struct LibraryGlassCircle: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(SpotType.roundSymbol(side: SpotTokens.glyph))
            .frame(width: SpotTokens.glyph, height: SpotTokens.glyph)
            .spotGlass(in: Circle())
            .contentShape(Circle())
    }
}
