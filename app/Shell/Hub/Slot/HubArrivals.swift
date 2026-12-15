import OpenspotCore
import SwiftUI

struct HubArrivals: View {
    let model: SpotsModel

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(model.hub.session.arrivals) { arrival in
                let rect = arrival.placement.rect
                StoreCardPreview(spot: arrival.card.entry.spot, face: arrival.card.face ?? .empty, size: arrival.placement.size, scale: 1, isOnPanel: true)
                    .opacity(SpotTheme.arrivalStrength)
                    .overlay {
                        ProgressView()
                            .controlSize(.small)
                    }
                    .offset(x: rect.minX, y: rect.minY)
                    .animation(nil) { $0.spotShown(model.carried != arrival.id) }
                    .accessibilityLabel("Installing \(arrival.card.entry.spot.name)")
                    .transition(.opacity)
            }
        }
        .allowsHitTesting(false)
    }
}
