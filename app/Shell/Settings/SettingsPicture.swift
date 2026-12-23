import OpenspotCore
import SwiftUI

struct SettingsPicture: View {
    let url: URL
    let side: CGFloat
    let fit: ContentMode
    @State private var picture: CGImage?
    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            if let picture {
                Image(decorative: picture, scale: displayScale).resizable().aspectRatio(contentMode: fit)
            }
        }
        .task(id: [url.path, String(colorScheme == .dark)]) {
            let pixels = Int(side * displayScale), isDark = colorScheme == .dark
            picture = await Task.detached(priority: .userInitiated) { [url] in PictureFile(path: url.path).find(isDark: isDark).image(shortSide: pixels) }.value
        }
    }
}
