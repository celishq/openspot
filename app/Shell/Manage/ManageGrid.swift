import OpenspotCore
import SwiftUI

struct ManageGrid: View {
    let model: SpotsModel
    let origin: CGPoint

    var body: some View {
        let manage = model.manage
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: SpotTokens.manageTile), spacing: SpotTokens.manageTileGap, alignment: .top)], spacing: SpotTokens.manageTileGap) {
                ForEach(manage.items) { item in
                    ManageTile(model: model, item: item, isPicked: manage.chosen.contains(item.id), origin: origin)
                }
            }
            .padding(SpotTokens.manageTileGap)
        }
        .overlay {
            if manage.items.isEmpty {
                Text(manage.place == .store ? "Loading the store…" : "No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
