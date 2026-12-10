import OpenspotCore
import SwiftUI

struct LibraryItemIcon: View {
    let model: SpotsModel
    let item: LibraryListItem
    let side: CGFloat

    var body: some View {
        switch item.kind {
        case .page(let section):
            SettingsTile(symbol: section.symbol, color: SpotTheme.settings(section), side: side)
        case .account:
            LibraryAccountIcon(model: model, side: side)
        case .spot(let spot), .store(let spot):
            SettingsSpotIcon(spot: spot, side: side)
        case .row(let row):
            SettingsTile(symbol: row.icon, color: row.section.map(SpotTheme.settings) ?? SpotTheme.settingsSpot(row.spot, symbol: nil), side: side)
        }
    }
}
