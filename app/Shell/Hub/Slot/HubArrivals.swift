import OpenspotCore
import SwiftUI

struct HubArrivals: View {
    let model: SpotsModel

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(model.hub.session.arrivals) { arrival in
                let rect = arrival.placement.rect
                CardPreview(spot: arrival.card.entry.spot, face: arrival.card.look?.face ?? .empty, size: arrival.placement.size, scale: 1, state: arrival.card.look)
                    .offset(x: rect.minX, y: rect.minY)
                    .animation(nil) { $0.spotShown(model.carried != arrival.id) }
                    .accessibilityLabel("Installing \(arrival.card.entry.spot.name)")
                    .transition(.opacity)
            }
        }
        .allowsHitTesting(false)
    }
}
