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
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, SpotTheme.mask], startPoint: .top, endPoint: .bottom)
                        .frame(height: SpotTokens.hubTileGap)
                    SpotTheme.mask
                }
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .overlay {
            if hub.isEmpty {
                Text("No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
