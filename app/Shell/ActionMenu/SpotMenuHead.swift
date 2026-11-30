import OpenspotCore
import SwiftUI

struct SpotMenuHead: View {
    let details: AttachmentDetails

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            NodeTree(tree: details.tree, pictureTimes: [:])
                .environment(\.spotNode, NodeContext(variants: AttachmentDetails.variants))
                .frame(width: SpotTokens.menuHeadWidth, height: SpotTokens.detailsContentHeight, alignment: .topLeading)
                .clipped()
                .accessibilityElement(children: .combine)
                .padding(.horizontal, SpotTokens.padding)
                .padding(.top, SpotTokens.detailsTop)
                .padding(.bottom, SpotTokens.detailsFoot)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Rectangle()
                .fill(SpotTheme.attachmentDivider)
                .frame(height: SpotTokens.dividerHeight)
        }
    }
}
