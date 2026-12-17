import OpenspotCore
import SwiftUI

struct SpotSharpIcon: View {
    let picture: Icon
    let size: CGFloat
    @Environment(\.displayScale) private var scale
    @State private var loaded: CGImage?

    var body: some View {
        if let path = picture.logo?.art ?? picture.image {
            let pixels = Int((size * scale).rounded())
            let cached = SpotIconStore.shared.cachedSharp(path, pixels: pixels)
            Group {
                if let image = cached ?? loaded {
                    Image(decorative: image, scale: scale).resizable()
                } else {
                    Color.clear
                }
            }
            .frame(width: size, height: size)
            .spotLoad(id: "\(pixels):\(path)", isDue: cached == nil) {
                loaded = await SpotIconStore.shared.sharp(path, pixels: pixels)
            }
        } else {
            SpotItemIcon(picture: picture, size: size)
        }
    }
}
