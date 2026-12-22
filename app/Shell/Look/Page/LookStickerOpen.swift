import OpenspotCore
import SwiftUI

struct LookStickerOpen<Row: View>: View {
    let model: SpotsModel
    let id: String
    var frame: LookFrame?
    @ViewBuilder let row: (Bool) -> Row

    var body: some View {
        row(model.lookSticker == id && (frame == nil || model.lookFrame == frame))
    }
}
