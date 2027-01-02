import OpenspotCore
import SwiftUI

struct ListHeading: View {
    let item: SpotItem
    let isSelected: () -> Bool

    var body: some View {
        let chip = SpotRoundShape(SurfaceEdge(radius: SpotTokens.headingCorner))
        HStack(spacing: SpotTokens.headingGap) {
            if item.picture != nil { SpotItemPicture(item: item, size: SpotTokens.headingIcon) }
            Text(item.title)
                .font(SpotType.detail.weight(.semibold))
                .lineLimit(1)
            if item.isSelectable { Image(systemName: "chevron.right").font(SpotType.detail.weight(.semibold)) }
        }
        .modifier(SpotSecondaryText())
        .padding(.horizontal, SpotTokens.headingInset)
        .frame(height: SpotTokens.headingHeight)
        .modifier(SpotLiveSelectionRing(isSelected: isSelected, shape: chip, marksMenu: true))
        .contentShape(chip)
        .padding(.leading, SpotTokens.padding - SpotTokens.headingInset)
        .frame(maxWidth: .infinity, minHeight: SpotTokens.listHeading, maxHeight: SpotTokens.listHeading, alignment: .bottomLeading)
        .accessibilityAddTraits(.isHeader)
    }
}
