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
            HubPlainSymbol(symbol: section.symbol, side: side)
        case .spot(let spot):
            SpotIcon(spot: spot, side: side)
        case .setting(let found) where found.row.isOfApp:
            HubPlainSymbol(symbol: found.row.icon, side: side)
        case .setting(let found):
            IconTile(symbol: found.row.icon, color: SpotTheme.settingsSpot(found.row.spot, symbol: nil), side: side)
        }
    }
}
