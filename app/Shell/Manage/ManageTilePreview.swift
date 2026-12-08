import OpenspotCore
import SwiftUI

struct ManageTilePreview: View {
    let model: SpotsModel
    let id: String
    let spot: Spot
    let box: CGSize

    var body: some View {
        if let entry = model.entry(id) {
            StoreCardPreview(spot: entry.spot, face: entry.state.face, size: entry.size, scale: ManageTile.scale(of: entry.size, in: box), state: entry.state)
        } else {
            SettingsSpotIcon(spot: spot, side: SpotTokens.storePreviewIcon)
        }
    }
}
