import OpenspotCore
import SwiftUI

struct HubItemIcon: View {
    let model: SpotsModel
    let icon: HubIcon
    let side: CGFloat

    var body: some View {
        switch icon {
        case .page(.account):
            HubAccountIcon(model: model, side: side)
        case .page(let section):
            IconTile(symbol: section.symbol, color: SpotTheme.settings(section), side: side)
        case .spot(let spot):
            SpotIcon(spot: spot, side: side)
        case .setting(let found):
            IconTile(symbol: found.row.icon, color: found.row.section.map(SpotTheme.settings) ?? SpotTheme.settingsSpot(found.row.spot, symbol: nil), side: side)
        }
    }
}
