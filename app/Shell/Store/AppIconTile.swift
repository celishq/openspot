import AppKit
import OpenspotCore
import SwiftUI

struct AppIconTile: View {
    let side: CGFloat

    var body: some View {
        Image(nsImage: NSApp.applicationIconImage)
            .resizable()
            .frame(width: side / (1 - 2 * SpotTokens.appIconMargin), height: side / (1 - 2 * SpotTokens.appIconMargin))
            .frame(width: side, height: side)
            .clipShape(SpotRoundShape(radius: side * SpotTokens.settingsTileCorner))
            .modifier(SettingsTileLight(side: side, isLit: false))
    }
}
