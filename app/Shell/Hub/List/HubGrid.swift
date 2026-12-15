import OpenspotCore
import SwiftUI

struct HubGrid: View {
    let model: SpotsModel

    var body: some View {
        let hub = model.hub
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: SpotTokens.hubTileLeast, maximum: SpotTokens.hubTile), spacing: SpotTokens.hubTileGap, alignment: .top)], alignment: .leading, spacing: SpotTokens.hubTileGap) {
                ForEach(hub.groups) { group in
                    Section {
                        if !group.isFolded {
                            ForEach(group.items) { item in
                                HubTile(model: model, item: item, isPicked: hub.chosen.contains(item.id))
                            }
                        }
                    } header: {
                        if !group.title.isEmpty {
                            VStack(alignment: .leading, spacing: 0) {
                                HubSectionHead(model: model, group: group, isFirst: group.id == hub.groups.first?.id)
                                if group.state == .empty {
                                    StoreEmpty(model: model)
                                } else if let state = group.state {
                                    HubStoreState(state: state)
                                }
                            }
                        }
                    }
                }
            }
            .scrollTargetLayout()
            .modifier(HubGridPointer(model: model))
        }
        .contentMargins(.vertical, SpotTokens.hubTileGap, for: .scrollContent)
        .contentMargins(.horizontal, SpotTokens.hubMargin, for: .scrollContent)
        .modifier(HubScroll(hub: hub))
        .overlay {
            if hub.isEmpty {
                Text("No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
