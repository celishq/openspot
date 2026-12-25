import OpenspotCore
import SwiftUI

struct HubItemIcon: View {
    let model: SpotsModel
    let kind: HubListItem.Kind
    let side: CGFloat

    var body: some View {
        switch kind {
        case .page(.account):
            HubAccountIcon(model: model, side: side)
        case .page(let section):
            IconTile(symbol: section.symbol, color: SpotTheme.settings(section), side: side)
        case .spot(let own):
            SpotIcon(spot: own.spot, side: side)
        case .store(let offered):
            SpotIcon(spot: offered.spot, side: side)
        case .setting(let found):
            IconTile(symbol: found.row.icon, color: found.row.section.map(SpotTheme.settings) ?? SpotTheme.settingsSpot(found.row.spot, symbol: nil), side: side)
        }
    }
}
