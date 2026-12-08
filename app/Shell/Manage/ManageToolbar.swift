import OpenspotCore
import SwiftUI

struct ManageToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let manage = model.manage
        let choice = manage.choice
        ToolbarItemGroup(placement: .navigation) {
            Button { model.goBack() } label: { Label("Back", systemImage: "chevron.left") }
                .disabled(!manage.canGoBack)
                .keyboardShortcut("[", modifiers: .command)
                .help("Back")
            Button { model.goForward() } label: { Label("Forward", systemImage: "chevron.right") }
                .disabled(!manage.canGoForward)
                .keyboardShortcut("]", modifiers: .command)
                .help("Forward")
        }
        if choice.count > 1 {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Add to Panel") { model.addChosenToPanel() }
                    .disabled(!choice.adds)
                Button("Remove from Panel") { model.removeChosenFromPanel() }
                    .disabled(!choice.removes)
                if choice.trashes {
                    Button("Move to Trash") { model.trashChosen() }
                }
            }
        } else if manage.place == .updates {
            ToolbarItem(placement: .primaryAction) {
                Button("Update All") { model.updateAll() }
            }
        }
        ToolbarItemGroup(placement: .primaryAction) {
            if !manage.isSearching {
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
            Button { model.showPickedMenu() } label: { Label("Actions", systemImage: "ellipsis.circle") }
                .disabled(manage.pickedItem?.isYours != true)
                .help("Actions")
        }
    }
}
