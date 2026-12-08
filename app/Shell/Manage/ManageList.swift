import OpenspotCore
import SwiftUI

struct ManageList: View {
    let model: SpotsModel

    var body: some View {
        let manage = model.manage
        ScrollView {
            LazyVStack(spacing: SpotTokens.manageRowGap) {
                ForEach(manage.items) { item in
                    ManageRow(model: model, item: item, place: manage.place, isPicked: manage.picked == item.id)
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
