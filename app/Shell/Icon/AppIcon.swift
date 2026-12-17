import OpenspotCore
import SwiftUI

struct AppIcon: View {
    var path = Bundle.main.bundlePath
    let side: CGFloat

    var body: some View {
        SpotNativeIcon(path: path, size: side / (1 - 2 * SpotTokens.appIconMargin))
            .frame(width: side, height: side)
            .clipShape(SpotRoundShape(radius: side * SpotTokens.pageTileCorner))
            .modifier(IconTileLight(side: side, isLit: false))
    }
}
