import AppKit
import OpenspotCore
import SwiftUI

struct AccessDragView: View {
    let app: URL
    let name: String
    let icon: NSImage
    let place: String

    var body: some View {
        let shape = SpotRoundShape(SurfaceEdge(toast: SpotTokens.accessDragSize).inner(by: SpotTokens.accessDragPadding))
        HStack(spacing: SpotTokens.accessDragGap) {
            Image(nsImage: icon)
                .resizable()
                .frame(width: SpotTokens.accessDragIcon, height: SpotTokens.accessDragIcon)
            VStack(alignment: .leading, spacing: SpotTokens.pageLineGap) {
                Text("Drag \(name) into the list")
                    .font(SpotType.body.weight(.semibold))
                Text("Or turn it on under \(place).")
                    .font(SpotType.detail)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SpotTokens.accessDragPadding)
        .frame(width: SpotTokens.accessDragSize.width, height: SpotTokens.accessDragSize.height)
        .background { Color.clear.spotGlass(in: shape) }
        .contentShape(shape)
        .onDrag { NSItemProvider(object: app as NSURL) } preview: {
            Image(nsImage: icon)
                .resizable()
                .frame(width: SpotTokens.accessDragIcon, height: SpotTokens.accessDragIcon)
        }
        .accessibilityLabel("Drag \(name) into the list of \(place)")
    }
}
