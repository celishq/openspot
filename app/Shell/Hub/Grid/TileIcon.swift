import OpenspotCore
import SwiftUI

struct TileIcon: View {
    let spot: Spot

    var body: some View {
        let side = SpotTokens.hubStageIcon
        switch spot.icon {
        case .file, .image:
            SpotItemIcon(icon: spot.icon, size: side / IconBody.share)
                .frame(width: side, height: side)
                .clipShape(SpotRoundShape(radius: side * IconBody.corner))
        default:
            SpotIcon(spot: spot, side: side)
        }
    }
}
