import OpenspotCore
import SwiftUI

struct TileIcon: View {
    let spot: Spot

    var body: some View {
        let side = SpotTokens.hubStageIcon
        if case .logo(let logo)? = spot.fileIcon {
            LogoTile(logo: logo, side: side)
        } else if let icon = spot.fileIcon {
            SpotItemIcon(icon: icon, glyph: nil, symbol: nil, size: side / IconBody.share)
                .frame(width: side, height: side)
                .clipShape(SpotRoundShape(radius: side * IconBody.corner))
        } else {
            SpotIcon(spot: spot, side: side)
        }
    }
}
