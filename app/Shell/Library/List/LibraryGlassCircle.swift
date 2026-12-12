import OpenspotCore
import SwiftUI

struct LibraryGlassCircle: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.title3)
            .frame(width: SpotTokens.glyph, height: SpotTokens.glyph)
            .spotGlass(in: Circle())
            .contentShape(Circle())
    }
}
