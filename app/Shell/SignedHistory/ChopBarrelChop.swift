import OpenspotCore
import SwiftUI

struct ChopBarrelChop: View, @preconcurrency Animatable {
    let author: Author
    let barrel: ChopBarrel
    let index: Int
    let showsKey: Bool
    var front: Double

    var animatableData: Double {
        get { front }
        set { front = newValue }
    }

    var body: some View {
        let place = barrel.place(of: index, front: front)
        let side = SpotTokens.chopTile
        ChopFlip(
            turn: showsKey ? 1 : 0, radius: SpotTokens.chopTileRadius,
            front: ChopFace(key: author.account, chop: author.chop, side: side, showsSeal: false, tilts: false).frame(width: side, height: side),
            back: ChopKeyEmblem(key: author.account, side: side).frame(width: side, height: side)
        )
        .frame(width: side, height: side)
        .overlay(alignment: .bottomTrailing) {
            ChopMark(key: author.account, chop: author.chop, side: side, showsKey: showsKey).opacity(place.focus)
        }
        .shadow(color: SpotTheme.chopShadow, radius: SpotTokens.chopMarkShadow, y: SpotTokens.chopMarkShadowDrop)
        .contentShape(Rectangle())
        .scaleEffect(place.side / side)
        .offset(x: place.center.x - side / 2, y: place.center.y - side / 2)
        .opacity(place.opacity)
        .allowsHitTesting(place.opacity > 0)
        .accessibilityAddTraits(.isButton)
        .help(author.name)
    }
}
