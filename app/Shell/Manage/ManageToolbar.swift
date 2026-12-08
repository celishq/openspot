import OpenspotCore
import SwiftUI

struct ManageToolbar: View {
    let model: SpotsModel
    @FocusState private var isSearching: Bool

    var body: some View {
        let manage = model.manage
        HStack(spacing: SpotTokens.settingsGroupGap) {
            HStack(spacing: SpotTokens.pageToolbarTitleGap) {
                Button { model.goBack() } label: { Image(systemName: "chevron.left") }
                    .disabled(!manage.canGoBack)
                    .keyboardShortcut("[", modifiers: .command)
                    .help("Back")
                Button { model.goForward() } label: { Image(systemName: "chevron.right") }
                    .disabled(!manage.canGoForward)
                    .keyboardShortcut("]", modifiers: .command)
                    .help("Forward")
            }
            .buttonStyle(.borderless)
            Text(title)
                .font(SpotType.settingsPageTitle)
                .lineLimit(1)
            Spacer(minLength: 0)
            let choice = manage.choice
            if choice.count > 1 {
                Text("\(choice.count) selected")
                    .foregroundStyle(.secondary)
                Button("Add to Panel") { model.addChosenToPanel() }
                    .disabled(!choice.adds)
                Button("Remove from Panel") { model.removeChosenFromPanel() }
                    .disabled(!choice.removes)
                if choice.trashes {
                    Button("Move to Trash") { model.trashChosen() }
                }
            } else if manage.place == .updates {
                Button("Update All") { model.updateAll() }
            }
            if !manage.isSearching {
                SpotSegments("View", selection: Binding(get: { manage.layout }, set: { model.show(layout: $0) }), options: ManageLayout.allCases.map { ($0.title, $0) }, symbols: ManageLayout.allCases.map(\.symbol))
                Menu {
                    Picker("Group By", selection: Binding(get: { manage.grouping }, set: { model.show(grouping: $0) })) {
                        ForEach(ManageGrouping.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.inline)
                    Button("Kind") {}
                        .disabled(true)
                } label: {
                    Image(systemName: "square.grid.3x1.below.line.grid.1x2")
                }
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Group By")
            }
            Button { model.showPickedMenu() } label: { Image(systemName: "ellipsis.circle") }
                .buttonStyle(.borderless)
                .disabled(manage.pickedItem?.isYours != true)
                .help("Actions")
            PageSearchField(query: Binding(get: { manage.query }, set: { model.searchManage($0) }), isSearching: $isSearching, submit: nil)
                .onExitCommand { model.searchManage("") }
                .frame(width: SpotTokens.manageSearch)
        }
        .padding(.horizontal, SpotTokens.pageMargin)
    }

    private var title: String {
        let manage = model.manage
        if manage.isSearching { return "Results" }
        if manage.opened != nil, let item = manage.pickedItem { return item.title }
        return manage.place.title
    }
}
