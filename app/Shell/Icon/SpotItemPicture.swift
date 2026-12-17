import OpenspotCore
import SwiftUI

struct SpotItemPicture: View {
    let item: SpotItem
    let size: CGFloat

    var body: some View {
        if let icon = item.cardIcon {
            SpotAttachmentCard(icon: icon, badge: item.badge.map(Thing.Kind.Badge.symbol), scale: SpotTokens.cardScale(on: size))
                .scaleEffect(SpotTokens.cardScale(on: size))
                .frame(width: size, height: size)
        } else {
            SpotItemIcon(icon: item.picture, size: size)
        }
    }
}
