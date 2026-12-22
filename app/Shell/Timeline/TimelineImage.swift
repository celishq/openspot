import OpenspotCore
import SwiftUI

struct TimelineImage<Shown: View, Missing: View>: View {
    let path: String?
    @ViewBuilder let shown: (Image) -> Shown
    @ViewBuilder let missing: () -> Missing
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                shown(Image(decorative: image, scale: SpotTokens.pictureScale))
            } else {
                missing()
            }
        }
        .task(id: path) {
            guard let path else { return image = nil }
            image = await SpotPictureStore.shared.image(SpotPictureStore.Key(path: path, changed: nil))
        }
    }
}
