import OpenspotCore
import SwiftUI

struct AccountSignLayerTile: View {
    let key: String
    let chop: Chop
    let layer: ChopLayer
    let isTargeted: Bool
    @State private var lean = CGPoint.zero

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.accountLayerCorner)
        let room = SpotTokens.accountLayerTile - SpotTokens.accountLayerInset * 2
        ChopFace(key: key, chop: chop, side: room, light: lean, layer: layer)
            .chopLean($lean, side: SpotTokens.accountLayerTile)
            .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: shape)
            .overlay { shape.strokeBorder(isTargeted ? Color.accentColor : .clear, lineWidth: SpotTokens.accountCardRing) }
            .accessibilityLabel("\(layer.title) preview")
    }
}
