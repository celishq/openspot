import OpenspotCore
import SwiftUI

struct LibraryCardFlash: View {
    let flash: LibraryFlash

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let card = flash.changed {
                let rect = card.rect
                SpotTheme.ink.ring(of: SpotRoundShape(SurfaceEdge(card: card.size)), width: SpotTokens.ring)
                    .frame(width: rect.width, height: rect.height)
                    .offset(x: rect.minX, y: rect.minY)
            }
        }
        .keyframeAnimator(initialValue: 0.0, trigger: flash.flashes) { content, opacity in
            content.opacity(opacity)
        } keyframes: { _ in
            SpotMotion.flash
        }
        .allowsHitTesting(false)
    }
}
