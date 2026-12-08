import OpenspotCore
import SwiftUI

struct ManageToolbar: View {
    let model: SpotsModel
    @FocusState private var isSearching: Bool

    var body: some View {
        let manage = model.manage
        let isOpened = manage.isGrid && manage.opened != nil
        HStack(spacing: SpotTokens.settingsGroupGap) {
            if isOpened {
                Button { model.closeTile() } label: { Image(systemName: "chevron.left") }
                    .help("Back")
            }
            Text(title(isOpened: isOpened))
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
            } else {
                if manage.place == .updates {
                    Button("Update All") { model.updateAll() }
                }
                if let item = manage.pickedItem, !manage.isGrid || isOpened {
                    acts(of: item)
                }
            }
            if manage.place.hasLayouts, !manage.isSearching {
                Picker("View", selection: Binding(get: { manage.layout }, set: { model.show(layout: $0) })) {
                    ForEach(ManageLayout.allCases, id: \.self) { layout in
                        Image(systemName: layout.symbol)
                            .help(layout.title)
                            .tag(layout)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            PageSearchField(query: Binding(get: { manage.query }, set: { model.searchManage($0) }), isSearching: $isSearching, submit: nil)
                .onExitCommand { model.searchManage("") }
                .frame(width: SpotTokens.manageSearch)
        }
        .padding(.horizontal, SpotTokens.pageMargin)
    }

    private func title(isOpened: Bool) -> String {
        let manage = model.manage
        if manage.isSearching { return "Results" }
        if isOpened, let item = manage.pickedItem { return item.title }
        return manage.place.title
    }

    @ViewBuilder
    private func acts(of item: ManageItem) -> some View {
        switch item.kind {
        case .page, .row:
            EmptyView()
        case .spot:
            if item.hasUpdate {
                Button("Update") { model.updatePicked() }
            }
            if item.isOffPanel {
                Button("Add to Panel") { model.addPickedToPanel() }
            } else if item.isOnPanel {
                Button("Remove from Panel") { model.removePickedFromPanel() }
            }
        case .store:
            if !item.isInstalled {
                Button("Get") { model.getPicked() }
                    .disabled(model.arrangeStore?.page?.id != item.id)
            }
        }
    }
}
