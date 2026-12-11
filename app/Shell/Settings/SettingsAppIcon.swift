import OpenspotCore
import SwiftUI

struct SettingsAppIcon: View {
    let path: String
    let side: CGFloat

    var body: some View {
        SpotNativeIcon(path: path, size: side / (1 - 2 * SpotTokens.appIconMargin))
            .frame(width: side, height: side)
            .clipShape(SpotRoundShape(radius: side * SpotTokens.settingsTileCorner))
            .modifier(SettingsTileLight(side: side, isLit: false))
    }
}
