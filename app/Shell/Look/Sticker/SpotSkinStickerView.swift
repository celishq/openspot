import OpenspotCore
import SwiftUI

struct SpotSkinStickerView: View {
    let picture: URL
    @Environment(\.spotIsShown) private var isShown
    @Environment(\.spotMoves) private var moves
    @Environment(\.spotViewPlace) private var place
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        let frames = SpotSkinStickerFrames.shared.frames(of: picture)
        Group {
            if let frames {
                let plays = frames.images.count > 1 && !reducesMotion && place.plays(isShown: isShown, moves: moves)
                TimelineView(.animation(minimumInterval: frames.step, paused: !plays)) { time in
                    Image(decorative: frames.image(at: plays ? time.date : .distantPast), scale: 1)
                        .resizable()
                        .scaledToFit()
                }
            } else {
                Color.clear
            }
        }
        .task(id: picture) { await SpotSkinStickerFrames.shared.load(picture) }
    }
}
