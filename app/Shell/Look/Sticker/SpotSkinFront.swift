import OpenspotCore
import SwiftUI

struct SpotSkinFront: View {
    let rect: CGRect
    @Environment(\.spotWearsSkin) private var wearsSkin
    @Environment(\.spotSkinSpot) private var spot
    @Environment(\.spotSkinFrame) private var named
    @Environment(\.spotSkinTry) private var tried

    var body: some View {
        if wearsSkin, let spot {
            let frame = named ?? .sheet
            if let coat = tried?.worn ?? SpotSkinCoat.shared.worn(of: spot, on: frame) {
                SpotSkinStickers(stickers: coat.skin.on(frame).stickers.filter { $0.part == .cards }, depth: .front, room: rect)
            }
        }
    }
}
