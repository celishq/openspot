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
        ChopFace(key: key, chop: chop, side: room, showsSeal: false, tilts: false, light: lean, layer: layer)
            .rotation3DEffect(.degrees(lean.x * MotionTokens.cardTurn), axis: (x: 0, y: 1, z: 0), perspective: MotionTokens.cardPerspective)
            .rotation3DEffect(.degrees(-lean.y * MotionTokens.cardLean), axis: (x: 1, y: 0, z: 0), perspective: MotionTokens.cardPerspective)
            .frame(width: SpotTokens.accountLayerTile, height: SpotTokens.accountLayerTile)
            .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: shape)
            .overlay { shape.strokeBorder(isTargeted ? Color.accentColor : .clear, lineWidth: SpotTokens.accountCardRing) }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let at):
                    let next = CardTilt.pointer(at: at, side: SpotTokens.accountLayerTile)
                    withAnimation(SpotMotion.press) { lean = next }
                case .ended: withAnimation(SpotMotion.move) { lean = .zero }
                }
            }
            .accessibilityLabel("\(layer.title) preview")
    }
}
