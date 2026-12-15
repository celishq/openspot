import OpenspotCore
import SwiftUI

struct HubGrid: View {
    let model: SpotsModel
    @State private var shelf = TileShelf()

    var body: some View {
        let hub = model.hub
        let groups = hub.tiles
        let _ = shelf.take(groups)
        GeometryReader { room in
            TileGrid(
                model: model, shelf: shelf, groups: groups, bars: room.safeAreaInsets, chosen: hub.chosen, lifted: hub.session.lifted,
                palette: SpotLoadedTheme.shared.palette, goes: hub.listGoes
            )
            .ignoresSafeArea(edges: .vertical)
        }
        .overlay {
            if hub.isEmpty {
                Text("No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
