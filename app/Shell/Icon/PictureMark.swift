import OpenspotCore
import SwiftUI

struct PictureMark: View {
    let icon: Icon
    let size: CGFloat

    var body: some View {
        Rectangle()
            .frame(width: size, height: size)
            .mask {
                if let path = icon.image {
                    SpotSharpIcon(path: path, size: size)
                } else {
                    SpotItemIcon(icon: icon, size: size)
                }
            }
    }
}
