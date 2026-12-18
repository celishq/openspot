import OpenspotCore
import SwiftUI

struct SymbolMark: View {
    let symbol: String
    let side: CGFloat

    var body: some View {
        Image(systemName: symbol)
            .resizable()
            .scaledToFit()
            .symbolVariant(.fill)
            .fontWeight(SpotType.pageTileWeight)
            .frame(width: side * SpotType.pageTileBox, height: side * SpotType.pageTileBox)
            .offset(SpotTokens.pageTileNudge(of: symbol, box: side * SpotType.pageTileBox))
            .foregroundStyle(SpotTheme.settingsTileInk)
            .tileMarkShadow()
    }
}
