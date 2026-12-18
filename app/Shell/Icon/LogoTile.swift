import OpenspotCore
import SwiftUI

struct LogoTile: View {
    let logo: Logo
    let side: CGFloat

    var body: some View {
        IconTile(color: Color(rgb: logo.ground), side: side, subject: logo) {
            SpotSharpIcon(path: logo.art, size: side)
                .clipShape(SpotRoundShape(radius: side * SpotTokens.pageTileCorner))
                .tileMarkShadow()
        }
    }
}
