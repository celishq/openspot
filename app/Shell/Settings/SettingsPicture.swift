import OpenspotCore
import SwiftUI

struct SettingsPicture: View {
    let url: URL
    let side: CGFloat
    let fit: ContentMode
    @State private var picture: CGImage?
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        ZStack {
            if let picture {
                Image(decorative: picture, scale: displayScale).resizable().aspectRatio(contentMode: fit)
            }
        }
        .task(id: url) {
            let pixels = Int(side * displayScale)
            picture = await Task.detached(priority: .userInitiated) { [url] in PictureFile(path: url.path).image(shortSide: pixels) }.value
        }
    }
}
