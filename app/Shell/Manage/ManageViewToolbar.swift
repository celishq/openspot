import OpenspotCore
import SwiftUI

struct ManageViewToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let manage = model.manage
        ToolbarSpacer(.flexible)
        ToolbarItemGroup(placement: .automatic) {
            ManageSwitch(title: "View", options: ManageLayout.allCases.map { ($0.title, $0.symbol, $0) }, selection: manage.shownLayout) {
                model.show(layout: $0)
            }
            .toolbarItemLeast()
            .disabled(manage.isSearching)
            Menu {
                Picker("Group By", selection: Binding(get: { manage.grouping }, set: { model.show(grouping: $0) })) {
                    ForEach(ManageGrouping.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.inline)
                Button("Kind") {}
                    .disabled(true)
            } label: {
                Label("Group By", systemImage: "square.grid.3x1.below.line.grid.1x2")
            }
            .toolbarItemLeast()
            .disabled(manage.isSearching)
            .help("Group By")
        }
    }
}
