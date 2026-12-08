import OpenspotCore
import SwiftUI

struct ManageList: View {
    let model: SpotsModel
    let origin: CGPoint

    var body: some View {
        let manage = model.manage
        ScrollView {
            LazyVStack(alignment: .leading, spacing: SpotTokens.manageRowGap) {
                if manage.isSearching {
                    group("Your spots", manage.found.yours)
                    group("Openspot Store", manage.found.store)
                    group("Settings", manage.found.settings)
                } else {
                    rows(manage.items)
                }
            }
            .padding(SpotTokens.manageRowPadding)
        }
        .overlay {
            if manage.items.isEmpty {
                Text(manage.isSearching ? "No results" : manage.place == .discover ? "Loading the store…" : "No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func group(_ title: String, _ items: [ManageItem]) -> some View {
        if !items.isEmpty {
            Text(title)
                .font(SpotType.settingsCap)
                .foregroundStyle(.secondary)
                .padding(.horizontal, SpotTokens.manageRowPadding)
                .padding(.top, SpotTokens.manageHeadTop)
            rows(items)
        }
    }

    private func rows(_ items: [ManageItem]) -> some View {
        let manage = model.manage
        return ForEach(items) { item in
            ManageRow(model: model, item: item, place: manage.place, isPicked: manage.chosen.contains(item.id), origin: origin)
        }
    }
}
