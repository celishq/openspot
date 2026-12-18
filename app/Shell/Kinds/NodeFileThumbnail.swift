import AppKit
import OpenspotCore
import SwiftUI

struct NodeFileThumbnail: View {
    let path: String
    @Environment(\.displayScale) private var scale
    @State private var image: NSImage?

    var body: some View {
        GeometryReader { room in
            Group {
                if let image {
                    Image(nsImage: image).resizable().scaledToFill()
                } else {
                    SpotItemIcon(icon: .file(path), size: SpotTokens.pictureSide(in: room.size))
                }
            }
            .frame(width: room.size.width, height: room.size.height)
            .spotLoad(id: path) { image = await FileThumbnail(path: path).image(side: max(room.size.width, room.size.height), scale: scale) }
        }
    }
}
