import OpenspotCore
import SwiftUI

struct HubItemIcon: View {
    let model: SpotsModel
    let item: HubListItem
    let side: CGFloat

    var body: some View {
        switch item.kind {
        case .page(.account):
            HubAccountIcon(model: model, side: side)
        case .page(let section):
            SettingsTile(symbol: section.symbol, color: SpotTheme.settings(section), side: side)
        case .spot(let spot), .store(let spot):
            SettingsSpotIcon(spot: spot, side: side)
        case .row(let row):
            SettingsTile(symbol: row.icon, color: row.section.map(SpotTheme.settings) ?? SpotTheme.settingsSpot(row.spot, symbol: nil), side: side)
        }
    }
}
