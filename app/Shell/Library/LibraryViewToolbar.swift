import OpenspotCore
import SwiftUI

struct LibraryViewToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let library = model.library
        ToolbarSpacer(.flexible)
        ToolbarItem(placement: .automatic) {
            Menu {
                ForEach([(LibraryLayout.list, KeyEquivalent("1")), (.icon, "2")], id: \.0) { layout, key in
                    Toggle(isOn: Binding(get: { library.shownLayout == layout }, set: { _ in model.show(layout: layout) })) {
                        Label("View as \(layout.title)", systemImage: layout.symbol)
                    }
                    .keyboardShortcut(key, modifiers: .command)
                }
                Divider()
                Picker("Group By", selection: Binding(get: { library.grouping }, set: { model.show(grouping: $0) })) {
                    ForEach(LibraryGrouping.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
            } label: {
                Label("View", systemImage: library.shownLayout.symbol)
            }
            .disabled(library.isSearching)
            .help("View")
        }
        .hidden(!library.isListShown)
    }
}
