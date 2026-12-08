import OpenspotCore
import SwiftUI

struct ManageViewToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let manage = model.manage
        ToolbarItem(placement: .automatic) {
            ManageFilter(model: model)
        }
        if !manage.isSearching {
            ToolbarSpacer(.flexible)
            ToolbarItemGroup(placement: .automatic) {
                Picker("View", selection: Binding(get: { manage.layout }, set: { model.show(layout: $0) })) {
                    ForEach(ManageLayout.allCases, id: \.self) { layout in
                        Label(layout.title, systemImage: layout.symbol)
                            .help(layout.title)
                            .tag(layout)
                    }
                }
                .pickerStyle(.segmented)
                .help("View")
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
                .help("Group By")
            }
        }
    }
}
