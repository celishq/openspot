import OpenspotCore
import SwiftUI

struct SpotMenuHead: View {
    let details: ThingHead
    let width: CGFloat
    var isAlone = false
    @Environment(\.spotViewPlace) private var place

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: SpotTokens.menuPadding) {
                if let band = details.band {
                    SheetPicture(arrived: SpotPictureStore.Key(path: band.picture, changed: nil), fits: true)
                        .environment(\.spotViewPlace, SpotViewPlace(model: place.model, place: .preview))
                        .frame(width: width, height: band.height)
                        .clipShape(SpotRoundShape(radius: SpotTokens.mediaRadius))
                }
                NodeTree(tree: details.tree, pictureTimes: [:])
                    .environment(\.spotNode, NodeContext(variants: ThingHead.variants))
                    .frame(width: width, height: details.textHeight, alignment: .leading)
                    .clipped()
            }
            .accessibilityElement(children: .combine)
            .padding(.horizontal, SpotTokens.menuHeadInset)
            .padding(.vertical, SpotTokens.menuPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            if !isAlone {
                Rectangle()
                    .fill(SpotTheme.attachmentDivider)
                    .frame(height: SpotTokens.dividerHeight)
            }
        }
    }
}
