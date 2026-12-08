import OpenspotCore
import SwiftUI

struct SpotArrangeCover: View {
    let glimpse: DesktopPicture?
    let desktop: DesktopPicture?

    var body: some View {
        ZStack(alignment: .topLeading) {
            SpotTheme.arrangeCover
                .contentShape(Rectangle())
            if let glimpse {
                DesktopFace(picture: glimpse)
            }
            if let desktop {
                DesktopFace(picture: desktop)
            }
        }
    }
}

private struct DesktopFace: View {
    let picture: DesktopPicture

    var body: some View {
        DesktopLayer(surface: picture.surface)
            .frame(width: picture.rect.width, height: picture.rect.height)
            .offset(x: picture.rect.minX, y: picture.rect.minY)
            .allowsHitTesting(false)
            .transition(.opacity)
    }
}
