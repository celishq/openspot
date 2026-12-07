import OpenspotCore
import SwiftUI

struct SpotArrangeFrost: View {
    let picture: DesktopPicture
    let room: CGRect
    let slots: [CGRect]

    var body: some View {
        DesktopLayer(image: picture.image)
            .frame(width: picture.rect.width, height: picture.rect.height)
            .offset(x: picture.rect.minX, y: picture.rect.minY)
            .mask(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    SpotRoundShape(radius: SpotTokens.arrangeRegionRadius)
                        .frame(width: room.width, height: room.height)
                        .offset(x: room.minX, y: room.minY)
                    ForEach(Array(slots.enumerated()), id: \.offset) { _, slot in
                        SpotRoundShape(SurfaceEdge(card: .small))
                            .frame(width: slot.width, height: slot.height)
                            .offset(x: slot.minX, y: slot.minY)
                    }
                }
            }
            .allowsHitTesting(false)
            .transition(.opacity)
    }
}
