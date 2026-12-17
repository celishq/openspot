import OpenspotCore
import SwiftUI

struct CardStickerHandles: View {
    let model: SpotsModel
    let id: String
    let card: SpotSize?

    var body: some View {
        if model.lookCard == id, model.lookSize == card {
            let shelf = model.lookStudio.shelf
            if shelf.target == LookTarget(id), !shelf.follows, let look = shelf.skin {
                GeometryReader { proxy in
                    SkinStickerHandles(model: model, shelf: shelf, skin: look, part: .cards, card: card, room: CGRect(origin: .zero, size: proxy.size))
                }
            }
        }
    }
}
