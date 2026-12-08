import OpenspotCore
import SwiftUI

struct ManageGrid: View {
    let model: SpotsModel

    var body: some View {
        let manage = model.manage
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: SpotTokens.manageTileLeast, maximum: SpotTokens.manageTile), spacing: SpotTokens.manageTileGap, alignment: .top)], alignment: .leading, spacing: SpotTokens.manageTileGap) {
                ForEach(manage.groups) { group in
                    Section {
                        if !group.isFolded {
                            ForEach(group.items) { item in
                                ManageTile(model: model, item: item, isPicked: manage.chosen.contains(item.id))
                            }
                        }
                    } header: {
                        if !group.title.isEmpty {
                            ManageSectionHead(model: model, group: group)
                        }
                    } footer: {
                        if let note = group.note, !group.isFolded {
                            Text(note)
                                .font(SpotType.settingsLine)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                if manage.showsImport {
                    Section {
                    } footer: {
                        ManageImportRow(model: model)
                            .padding(.top, SpotTokens.manageHeadTop)
                    }
                }
            }
            .scrollTargetLayout()
            .padding(.vertical, SpotTokens.manageTileGap)
            .padding(.horizontal, SpotTokens.pageMargin)
        }
        .modifier(ManageScroll(manage: manage))
        .overlay {
            if manage.isEmpty {
                Text("No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
