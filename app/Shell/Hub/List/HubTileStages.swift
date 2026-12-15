import OpenspotCore
import SwiftUI

struct HubTileStages: View {
    let model: SpotsModel
    let shelf: HubTileShelf

    var body: some View {
        ForEach(shelf.staged) { face in
            HubTileStage(model: model, shelf: shelf, face: face)
                .modifier(HubTileStill(sight: shelf.sight(of: face.id)))
                .allowsHitTesting(false)
                .layoutValue(key: HubTileSlot.Key.self, value: .stage(face.id))
        }
    }
}
