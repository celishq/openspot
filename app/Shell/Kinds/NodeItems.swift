import OpenspotCore
import SwiftUI

struct NodeItems: View {
    let size: CGSize
    @Environment(\.spotNode) private var context

    var body: some View {
        GeometryReader { room in
            if let items = context.host.items {
                SpotItemsView(host: items, room: room.size.height, width: room.size.width)
                    .mask(alignment: .top) { Rectangle().frame(height: room.size.height + SpotTokens.padding) }
            }
        }
        .frame(idealWidth: size.width, idealHeight: size.height)
    }
}
