import OpenspotCore
import SwiftUI

struct SettingsKeyIcon: View {
    let row: SettingRow
    let spot: Spot?
    var side = SpotTokens.pageKeyIcon

    var body: some View {
        if row.isOfApp {
            AppIconTile(side: side)
        } else if let spot {
            SettingsSpotIcon(spot: spot, side: side)
        } else {
            SettingsTile(symbol: row.icon, color: SpotTheme.settings(.keyboard), side: side)
        }
    }
}
