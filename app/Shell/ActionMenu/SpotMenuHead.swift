import OpenspotCore
import SwiftUI

struct SpotMenuHead: View {
    let details: AttachmentDetails
    let width: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            NodeTree(tree: details.tree, pictureTimes: [:])
                .environment(\.spotNode, NodeContext(variants: AttachmentDetails.variants))
                .frame(width: width, height: SpotTokens.menuHeadContent(room: details.room), alignment: .leading)
                .clipped()
                .accessibilityElement(children: .combine)
                .padding(.horizontal, SpotTokens.menuHeadInset)
                .padding(.vertical, SpotTokens.menuPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
            Rectangle()
                .fill(SpotTheme.attachmentDivider)
                .frame(height: SpotTokens.dividerHeight)
        }
    }
}
