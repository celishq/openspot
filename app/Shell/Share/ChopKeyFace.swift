import OpenspotCore
import SwiftUI

struct ChopKeyFace: View {
    let key: String
    let side: CGFloat

    var body: some View {
        let shape = SpotRoundShape(radius: side * SpotTokens.chopTileRadius / SpotTokens.chopTile)
        let room = side * SpotTokens.chopTileEmblem
        ZStack {
            shape.fill(SpotTheme.accent)
            shape.strokeBorder(SpotTheme.chopTileRim, lineWidth: SpotTokens.dividerHeight)
            CardEmblem(dots: KeyLook(key: key).emblem).fill(SpotTheme.chopSealDot).frame(width: room, height: room)
        }
        .frame(width: side, height: side)
    }
}
