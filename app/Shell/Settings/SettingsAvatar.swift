import OpenspotCore
import SwiftUI

struct SettingsAvatar: View {
    let side: CGFloat
    var key: String?
    var chop = Chop.plain

    var body: some View {
        if let key {
            PublisherChop(key: key, chop: chop, side: side, showsSeal: false, tilts: false)
        } else {
            Circle()
                .fill(SpotTheme.settingsAccountTile.gradient)
                .frame(width: side, height: side)
                .overlay(Image(systemName: "person.fill").font(SpotType.settingsTile(side: side)).foregroundStyle(SpotTheme.settingsTileInk))
        }
    }
}
