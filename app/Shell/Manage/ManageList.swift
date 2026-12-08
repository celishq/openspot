import OpenspotCore
import SwiftUI

struct ManageList: View {
    let model: SpotsModel

    var body: some View {
        let manage = model.manage
        ScrollView {
            LazyVStack(alignment: .leading, spacing: SpotTokens.manageRowGap) {
                ForEach(manage.groups) { group in
                    if !group.title.isEmpty {
                        ManageSectionHead(model: model, group: group)
                            .padding(.horizontal, SpotTokens.manageRowPadding)
                    }
                    if !group.isFolded {
                        ForEach(group.items) { item in
                            ManageRow(model: model, item: item, isPicked: manage.chosen.contains(item.id))
                        }
                    }
                }
            }
            .scrollTargetLayout()
            .padding(.vertical, SpotTokens.manageRowPadding)
            .padding(.horizontal, SpotTokens.pageMargin)
        }
        .modifier(ManageScroll(manage: manage))
        .overlay {
            if manage.isEmpty {
                Text(manage.isSearching ? "No results" : "No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
