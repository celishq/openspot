import OpenspotCore
import SwiftUI

struct CardStickerHandles: View {
    let model: SpotsModel
    let id: String
    let frame: LookFrame?
    let room: CGRect?

    var body: some View {
        if model.lookCard == id, let frame, model.lookFrame == frame {
            let shelf = model.lookStudio.shelf
            let sized = LookTarget.card(id, on: frame)
            let isOwn = sized.id.map { shelf.panel?.cardLooks[$0] != nil } ?? false
            if shelf.target == (isOwn ? sized : LookTarget(id)) || (!isOwn && shelf.target == sized), !shelf.follows || shelf.target != LookTarget(id), let look = shelf.skin {
                GeometryReader { proxy in
                    SkinStickerHandles(model: model, shelf: shelf, skin: look, part: .cards, frame: frame, room: room ?? CGRect(origin: .zero, size: proxy.size), picked: model.lookSticker)
                }
            }
        }
    }
}
