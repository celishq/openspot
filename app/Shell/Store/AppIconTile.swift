import OpenspotCore
import SwiftUI

struct AppIconTile: View {
    let side: CGFloat

    var body: some View {
        SpotNativeIcon(path: Bundle.main.bundlePath, size: side / (1 - 2 * SpotTokens.appIconMargin))
            .frame(width: side, height: side)
            .clipShape(SpotRoundShape(radius: side * SpotTokens.pageTileCorner))
            .modifier(SettingsTileLight(side: side, isLit: false))
    }
}
