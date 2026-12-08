import OpenspotCore
import SwiftUI

struct ManageTilePreview: View {
    let model: SpotsModel
    let id: String
    let spot: Spot
    let box: CGSize
    var limit: CGFloat = 1

    var body: some View {
        if let entry = model.entry(id) {
            StoreCardPreview(spot: entry.spot, face: entry.state.face, size: entry.size, scale: ManageTile.scale(of: entry.size, in: box, limit: limit), state: entry.state)
        } else {
            ManageTileIcon(spot: spot)
        }
    }
}
