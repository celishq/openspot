import OpenspotCore
import SwiftUI

struct ChopKeyEmblem: View {
    let key: String
    let side: CGFloat

    var body: some View {
        let room = side * SpotTokens.chopTileEmblem
        CardEmblem(dots: KeyLook(key: key).emblem).fill(SpotTheme.chopSealDot).frame(width: room, height: room)
    }
}
