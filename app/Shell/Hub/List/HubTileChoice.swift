import OpenspotCore
import SwiftUI

struct HubTileChoice: View {
    let model: SpotsModel
    let shelf: HubTileShelf
    let groups: [HubTileGroup]

    var body: some View {
        HubTiles(model: model, shelf: shelf, groups: groups, chosen: model.hub.chosen, ink: SpotTheme.ink, fill: SpotTheme.fill, goes: model.hub.listGoes)
    }
}
