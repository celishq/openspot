import OpenspotCore
import SwiftUI

struct LookStickerOpen<Row: View>: View {
    let model: SpotsModel
    let id: String
    @ViewBuilder let row: (Bool) -> Row

    var body: some View {
        row(model.lookSticker == id)
    }
}
