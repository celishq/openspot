import OpenspotCore
import SwiftUI

struct ManageTilePreview: View {
    let model: SpotsModel
    let id: String
    let spot: Spot
    let scale: CGFloat

    var body: some View {
        if let entry = model.entry(id) {
            StoreCardPreview(spot: entry.spot, face: entry.state.face, size: entry.size, scale: scale, state: entry.state)
        } else {
            ManageTileIcon(spot: spot)
        }
    }
}
