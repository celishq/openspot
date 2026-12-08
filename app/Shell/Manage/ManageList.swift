import OpenspotCore
import SwiftUI

struct ManageList: View {
    let model: SpotsModel

    var body: some View {
        let manage = model.manage
        List(selection: Binding(get: { manage.chosen }, set: { model.choose($0) })) {
            ForEach(manage.groups) { group in
                if group.title.isEmpty {
                    rows(of: group)
                } else {
                    Section(isExpanded: Binding(get: { !group.isFolded }, set: { if $0 == group.isFolded { model.fold(group.id) } })) {
                        rows(of: group)
                        if let note = group.note {
                            Text(note)
                                .font(SpotType.settingsLine)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .selectionDisabled()
                        }
                    } header: {
                        ManageSectionTitle(group: group)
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
            if manage.showsImport {
                ManageImportRow(model: model)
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
        ForEach(group.items) { item in
            ManageRow(model: model, item: item)
                .tag(item.id)
        }
    }
}
