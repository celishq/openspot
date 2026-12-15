import OpenspotCore
import SwiftUI

struct HubGrid: View {
    let model: SpotsModel
    @State private var shelf = HubTileShelf()

    var body: some View {
        let hub = model.hub
        let groups = hub.tiles
        let _ = shelf.take(groups)
        ScrollView {
            HubTileArrangement(sections: shelf.sections, words: HubTilePrint.words, laid: shelf.laid) {
                HubTileChoice(model: model, shelf: shelf, groups: groups)
                ForEach(groups.filter { !$0.head.title.isEmpty }) { group in
                    HubTileHead(model: model, group: group.head, isFirst: group.id == groups.first?.id)
                        .layoutValue(key: HubTileSlot.Key.self, value: .head(group.id))
                }
                HubTileStages(model: model, shelf: shelf)
            }
            .onGeometryChange(for: CGPoint.self, of: { $0.frame(in: .global).origin }) { [model] in
                model.hub.keep(gridOrigin: $0)
            }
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
