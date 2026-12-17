import OpenspotCore
import SwiftUI

struct LookMaterialPane: View {
    let shelf: SkinShelf
    let model: SpotsModel
    var card: String?
    let worn: Skin?
    @State private var isTouching = false

    var body: some View {
        LookMaterials(shelf: shelf, model: model, card: card, ensure: { if card == nil { _ = await model.lookStudio.ensurePanel() } }, isTouching: $isTouching)
    }
}
