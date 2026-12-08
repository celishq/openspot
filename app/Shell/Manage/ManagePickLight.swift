import OpenspotCore
import SwiftUI

struct ManagePickLight: View {
    let light: ManageLight

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let card = light.picked {
                let rect = card.rect
                SpotTheme.accent.ring(of: SpotRoundShape(SurfaceEdge(card: card.size)), width: SpotTokens.ring)
                    .frame(width: rect.width, height: rect.height)
                    .offset(x: rect.minX, y: rect.minY)
            }
            if let rect = light.landingRect {
                SpotRoundShape(SurfaceEdge(card: .small))
                    .strokeBorder(SpotTheme.accent.color, style: StrokeStyle(lineWidth: SpotTokens.ring, dash: [SpotTokens.windowGuideDash, SpotTokens.windowGuideDashGap]))
                    .frame(width: rect.width, height: rect.height)
                    .offset(x: rect.minX, y: rect.minY)
            }
        }
        .allowsHitTesting(false)
    }
}
