import AppKit
import OpenspotCore
import SwiftUI

struct AppTileView: View {
    let app: URL
    let name: String
    let icon: NSImage
    let place: String

    var body: some View {
        let shape = SpotRoundShape(SurfaceEdge(toast: SpotTokens.appTileSize).inner(by: SpotTokens.appTilePadding))
        HStack(spacing: SpotTokens.appTileGap) {
            Image(nsImage: icon)
                .resizable()
                .frame(width: SpotTokens.appTileIcon, height: SpotTokens.appTileIcon)
            VStack(alignment: .leading, spacing: SpotTokens.pageLineGap) {
                Text("Drag \(name) into the list")
                    .font(SpotType.body.weight(.semibold))
                Text("Or turn it on under \(place).")
                    .font(SpotType.detail)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SpotTokens.appTilePadding)
        .frame(width: SpotTokens.appTileSize.width, height: SpotTokens.appTileSize.height)
        .background { Color.clear.spotGlass(in: shape) }
        .contentShape(shape)
        .onDrag { NSItemProvider(object: app as NSURL) } preview: {
            Image(nsImage: icon)
                .resizable()
                .frame(width: SpotTokens.appTileIcon, height: SpotTokens.appTileIcon)
        }
        .accessibilityLabel("Drag \(name) into the list of \(place)")
    }
}
