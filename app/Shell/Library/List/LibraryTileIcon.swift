import OpenspotCore
import SwiftUI

struct LibraryTileIcon: View {
    let spot: Spot

    var body: some View {
        let side = SpotTokens.libraryStageIcon
        if let icon = spot.fileIcon {
            SpotItemIcon(icon: icon, glyph: nil, symbol: nil, size: side / IconBody.share)
                .frame(width: side, height: side)
                .clipShape(SpotRoundShape(radius: side * IconBody.corner))
        } else {
            SettingsSpotIcon(spot: spot, side: side)
        }
    }
}
