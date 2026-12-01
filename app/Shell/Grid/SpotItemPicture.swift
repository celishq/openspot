import OpenspotCore
import SwiftUI

struct SpotItemPicture: View {
    let item: SpotItem
    let size: CGFloat

    var body: some View {
        if let look = item.cardLook {
            SpotAttachmentCard(look: look, badge: item.badge.map(Subject.Kind.Badge.symbol), scale: SpotTokens.cardScale(on: size))
                .scaleEffect(SpotTokens.cardScale(on: size))
                .frame(width: size, height: size)
        } else {
            SpotItemIcon(item: item, size: size)
        }
    }
}
