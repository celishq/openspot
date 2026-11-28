import OpenspotCore
import SwiftUI

struct SpotArrangeCover: View {
    let desktop: DesktopPicture?

    var body: some View {
        ZStack(alignment: .topLeading) {
            SpotTheme.arrangeCover
                .contentShape(Rectangle())
            if let desktop {
                DesktopLayer(image: desktop.image)
                    .frame(width: desktop.rect.width, height: desktop.rect.height)
                    .offset(x: desktop.rect.minX, y: desktop.rect.minY)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
    }
}
