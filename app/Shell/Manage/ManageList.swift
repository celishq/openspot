import AppKit
import OpenspotCore
import SwiftUI

struct ManageList: View {
    let model: SpotsModel

    var body: some View {
        let manage = model.manage
        List(selection: Binding(get: { manage.chosen }, set: { model.choose($0, isKey: NSApp.currentEvent?.type == .keyDown) })) {
            ForEach(manage.groups) { group in
                if group.title.isEmpty {
                    rows(of: group)
                } else {
                    Section(isExpanded: Binding(get: { !group.isFolded }, set: { if $0 == group.isFolded { model.fold(group.id) } })) {
                        rows(of: group)
                    } header: {
                        HStack(spacing: SpotTokens.manageRowPadding) {
                            ManageSectionTitle(group: group)
                            if group.updatesAll {
                                ManageUpdateAll(model: model)
                            }
                        }
                        .padding(.trailing, SpotTokens.manageHeadCountInset)
                    }
                }
            }
            if let elsewhere = manage.elsewhere {
                Button { model.show(tab: elsewhere.tab) } label: {
                    Label(elsewhere.title, systemImage: elsewhere.tab.symbol)
                        .foregroundStyle(SpotTheme.accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .selectionDisabled()
            }
        }
        .listStyle(.sidebar)
        .contextMenu(forSelectionType: String.self, menu: { _ in }, primaryAction: { ids in
            if ids.count == 1, let id = ids.first { model.openItem(id) }
        })
        .modifier(ManageScroll(manage: manage))
        .overlay {
            if manage.isEmpty, manage.elsewhere == nil {
                Text(manage.isSearching ? "No results" : "No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func rows(of group: ManageGroup) -> some View {
        Group {
            ForEach(group.items) { item in
                ManageRow(model: model, item: item)
                    .tag(item.id)
            }
            if let showAll = group.showAll {
                Button { model.showAll(in: group.id) } label: {
                    Text(showAll)
                        .foregroundStyle(SpotTheme.accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .selectionDisabled()
            }
        }
    }
}
