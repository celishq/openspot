import OpenspotCore
import SwiftUI

struct ChopBarrelChop: View, @preconcurrency Animatable {
    let author: Author
    let barrel: ChopBarrel
    let index: Int
    var front: Double

    var animatableData: Double {
        get { front }
        set { front = newValue }
    }

    var body: some View {
        let place = barrel.place(of: index, front: front)
        let side = SpotTokens.chopTile
        ChopFace(key: author.account, chop: author.chop, side: side, showsSeal: false, tilts: false)
            .frame(width: side, height: side)
            .overlay(alignment: .bottomTrailing) {
                ChopMark(key: author.account, chop: author.chop, side: side, showsKey: false).opacity(place.focus)
            }
            .shadow(color: SpotTheme.chopShadow, radius: SpotTokens.chopMarkShadow, y: SpotTokens.chopMarkShadowDrop)
            .contentShape(Rectangle())
            .scaleEffect(place.side / side)
            .offset(x: place.center.x - side / 2, y: place.center.y - side / 2)
            .opacity(place.opacity)
            .accessibilityAddTraits(.isButton)
            .help(author.name)
    }
}
