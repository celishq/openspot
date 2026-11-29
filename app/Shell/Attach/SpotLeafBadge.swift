import OpenspotCore
import SwiftUI

struct SpotLeafBadge<Glyph: View>: View {
    let side: CGFloat
    let radius: CGFloat
    let font: Font
    @ViewBuilder let glyph: Glyph

    var body: some View {
        glyph
            .font(font)
            .modifier(SpotSecondaryText())
            .offset(x: SpotTokens.badgeNudge, y: SpotTokens.badgeNudge)
            .frame(width: side, height: side)
            .background(SpotLeafShape(radius: radius).fill(SpotTheme.badgeFace))
            .overlay(alignment: .topLeading) { SpotLeafShape(radius: radius, isSeam: true).stroke(SpotTheme.attachmentRim, lineWidth: SpotTokens.attachmentBorder) }
    }
}
