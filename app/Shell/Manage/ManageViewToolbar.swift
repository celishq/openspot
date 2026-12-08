import OpenspotCore
import SwiftUI

struct ManageViewToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let manage = model.manage
        ToolbarItem(placement: .automatic) {
            ManageFilter(model: model)
        }
        ToolbarSpacer(.flexible)
        ToolbarItemGroup(placement: .automatic) {
            HStack(spacing: 0) {
                ForEach(ManageLayout.allCases, id: \.self) { layout in
                    ManageIconButton(title: layout.title, symbol: layout.symbol, isOn: layout == manage.shownLayout) {
                        model.show(layout: layout)
                    }
                }
            }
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
            .disabled(manage.isSearching)
            .help("Group By")
        }
    }
}
