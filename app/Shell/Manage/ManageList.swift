import OpenspotCore
import SwiftUI

struct ManageList: View {
    let model: SpotsModel
    let origin: CGPoint

    var body: some View {
        let manage = model.manage
        let chosen = manage.chosen
        ScrollView {
            LazyVStack(spacing: SpotTokens.manageRowGap) {
                ForEach(manage.items) { item in
                    ManageRow(model: model, item: item, place: manage.place, isPicked: chosen.contains(item.id), origin: origin)
                }
            }
            .padding(SpotTokens.manageRowPadding)
        }
        .overlay {
            if manage.items.isEmpty {
                Text(manage.place == .discover ? "Loading the store…" : "No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
