import OpenspotCore
import SwiftUI

struct LogoTile: View {
    let logo: Logo
    let side: CGFloat

    var body: some View {
        let shape = SpotRoundShape(radius: side * SpotTokens.pageTileCorner)
        shape
            .fill(LinearGradient(colors: [Color(cgColor: logo.paint)], startPoint: .top, endPoint: .bottom))
            .frame(width: side, height: side)
            .overlay {
                SpotSharpIcon(picture: .logo(logo), size: side)
                    .clipShape(shape)
                    .shadow(color: SpotTheme.settingsTileGlyphShadow, radius: SpotTokens.pageTileGlyphShadowRadius, y: SpotTokens.pageTileGlyphShadowDrop)
            }
            .modifier(IconTileLight(side: side))
    }
}
