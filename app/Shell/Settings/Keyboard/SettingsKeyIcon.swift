import OpenspotCore
import SwiftUI

struct SettingsKeyIcon: View {
    let row: SettingRow
    let spot: Spot?
    var side = SpotTokens.pageKeyIcon

    var body: some View {
        if row.isOfApp {
            AppIcon(side: side)
        } else if let spot {
            SpotIcon(spot: spot, side: side)
        } else {
            IconTile(symbol: row.icon, color: SpotTheme.settings(.keyboard), side: side)
        }
    }
}
