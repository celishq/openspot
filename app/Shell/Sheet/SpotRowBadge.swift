import OpenspotCore
import SwiftUI

struct SpotRowBadge: View {
    let symbol: String?

    var body: some View {
        if let symbol {
            Image(systemName: symbol)
                .font(SpotType.rowBadge)
                .modifier(SpotSecondaryText())
                .offset(x: SpotTokens.attachmentBadgeNudge, y: SpotTokens.attachmentBadgeNudge)
                .frame(width: SpotTokens.rowBadge, height: SpotTokens.rowBadge)
                .background(SpotLeafShape(radius: SpotTokens.rowBadgeRadius).fill(SpotTheme.attachmentBadgeFace))
                .overlay(alignment: .topLeading) { SpotLeafShape(radius: SpotTokens.rowBadgeRadius, isSeam: true).stroke(SpotTheme.attachmentRim, lineWidth: SpotTokens.attachmentBorder) }
        }
    }
}
