import OpenspotCore
import SwiftUI

struct HubStickers: View {
    let model: SpotsModel
    let shelf: ThemeShelf

    var body: some View {
        if model.lookCard == nil, shelf.target == .panel, let panel = shelf.panel {
            let room = SpotSkinPanel.size
            SkinStickerHandles(model: model, shelf: shelf, skin: panel, part: .panel, frame: nil, room: CGRect(x: SpotTokens.halo, y: SpotTokens.halo, width: room.width, height: room.height), reach: SpotTokens.halo, picked: model.lookSticker)
        }
    }
}
