import OpenspotCore
import SwiftUI

struct ManageViewToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let manage = model.manage
        if manage.isListShown {
            ToolbarSpacer(.flexible)
            ToolbarItem(placement: .automatic) {
                Menu {
                    ForEach([(ManageLayout.list, KeyEquivalent("1")), (.icon, "2")], id: \.0) { layout, key in
                        Toggle(isOn: Binding(get: { manage.shownLayout == layout }, set: { _ in model.show(layout: layout) })) {
                            Label("View as \(layout.title)", systemImage: layout.symbol)
                        }
                        .keyboardShortcut(key, modifiers: .command)
                    }
                    Divider()
                    Picker("Group By", selection: Binding(get: { manage.grouping }, set: { model.show(grouping: $0) })) {
                        ForEach(ManageGrouping.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.menu)
                } label: {
                    Label("View", systemImage: manage.shownLayout.symbol)
                }
                .disabled(manage.isSearching)
                .help("View")
            }
        }
    }
}
