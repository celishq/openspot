import OpenspotCore
import SwiftUI

struct ChopSeal: View {
    let look: KeyLook
    let side: CGFloat

    var body: some View {
        let room = side * SpotTokens.chopSealRoom
        ZStack {
            Circle().fill(SpotTheme.accent)
            Circle().strokeBorder(SpotTheme.chopSealRing, lineWidth: max(1, side * SpotTokens.chopSealRim))
            CardEmblem(dots: look.emblem).fill(SpotTheme.chopSealDot).frame(width: room, height: room)
        }
        .frame(width: side, height: side)
        .help("Made from the key that signed this spot")
    }
}
