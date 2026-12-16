import OpenspotCore
import SwiftUI

struct ChopTurn: View {
    let key: String
    let chop: Chop
    let side: CGFloat
    let showsKey: Bool
    var light = CGPoint.zero
    var showsMark = false

    var body: some View {
        ChopFlip(
            turn: showsKey ? 1 : 0, radius: SpotTokens.chopRadius(side: side),
            front: ChopFace(key: key, chop: chop, side: side, light: light),
            back: ChopKeyEmblem(key: key, side: side).frame(width: side, height: side)
        )
        .frame(width: side, height: side)
        .overlay(alignment: .bottomTrailing) { if showsMark { ChopMark(key: key, chop: chop, side: side, showsKey: showsKey) } }
    }
}
