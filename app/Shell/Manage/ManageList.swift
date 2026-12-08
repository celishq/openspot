import OpenspotCore
import SwiftUI

struct ManageList: View {
    let model: SpotsModel
    @State private var columns = ManageColumns.widths.count

    var body: some View {
        let manage = model.manage
        VStack(spacing: 0) {
            ManageListHeader(columns: columns)
            Divider()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: SpotTokens.manageRowGap) {
                    ForEach(manage.groups) { group in
                        if !group.title.isEmpty {
                            Text(group.title)
                                .font(SpotType.settingsCap)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, SpotTokens.manageRowPadding)
                                .padding(.top, SpotTokens.manageHeadTop)
                        }
                        ForEach(group.items) { item in
                            ManageRow(model: model, item: item, place: manage.place, isPicked: manage.chosen.contains(item.id), columns: columns)
                        }
                    }
                }
                .padding(SpotTokens.manageRowPadding)
            }
        }
        .onGeometryChange(for: Int.self, of: { ManageColumns.count(in: $0.size.width) }) { columns = $0 }
        .overlay {
            if manage.items.isEmpty {
                Text(manage.isSearching ? "No results" : manage.place == .store ? "Loading the store…" : "No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
