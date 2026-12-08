import OpenspotCore
import SwiftUI

struct ManageViewToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let manage = model.manage
        ToolbarSpacer(.flexible)
        ToolbarItem(placement: .automatic) {
            Menu {
                Picker("View", selection: Binding(get: { manage.shownLayout }, set: { model.show(layout: $0) })) {
                    ForEach([ManageLayout.list, .icon], id: \.self) { layout in
                        Label("View as \(layout.title)", systemImage: layout.symbol).tag(layout)
                    }
                }
                .pickerStyle(.inline)
                Picker("Group By", selection: Binding(get: { manage.grouping }, set: { model.show(grouping: $0) })) {
                    ForEach(ManageGrouping.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
            } label: {
                Label("View", systemImage: manage.shownLayout.symbol)
            }
            .toolbarItemLeast()
            .disabled(manage.isSearching)
            .help("View")
        }
    }
}
