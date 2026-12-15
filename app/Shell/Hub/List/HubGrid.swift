import OpenspotCore
import SwiftUI

struct HubGrid: View {
    let model: SpotsModel
    @State private var shelf = HubTileShelf()

    var body: some View {
        let hub = model.hub
        let groups = hub.tiles
        let _ = shelf.take(groups)
        GeometryReader { room in
            HubTiles(
                model: model, shelf: shelf, groups: groups, foot: room.safeAreaInsets.bottom, chosen: hub.chosen, lifted: hub.session.lifted,
                palette: SpotLoadedTheme.shared.palette, goes: hub.listGoes
            )
            .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) {
            LinearGradient(colors: [Color(nsColor: .windowBackgroundColor), Color(nsColor: .windowBackgroundColor).opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: SpotTokens.hubTileGap)
                .allowsHitTesting(false)
        }
        .overlay {
            if hub.isEmpty {
                Text("No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
