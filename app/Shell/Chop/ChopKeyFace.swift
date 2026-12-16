import OpenspotCore
import SwiftUI

struct ChopKeyFace: View {
    let key: String
    let side: CGFloat

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.chopRadius(side: side))
        ZStack {
            shape.fill(SpotTheme.accent)
            shape.strokeBorder(SpotTheme.chopTileRim, lineWidth: SpotTokens.dividerHeight)
            ChopKeyEmblem(key: key, side: side)
        }
        .frame(width: side, height: side)
    }
}
