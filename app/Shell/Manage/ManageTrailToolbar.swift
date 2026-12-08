import OpenspotCore
import SwiftUI

struct ManageTrailToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let manage = model.manage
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
        if let item = manage.pickedItem {
            ToolbarItem(placement: .navigation) {
                HStack(spacing: SpotTokens.settingsGroupGap) {
                    ManageItemIcon(model: model, item: item, side: SpotTokens.manageListIcon)
                    Text(item.title)
                        .font(.headline)
                        .lineLimit(1)
                }
            }
            .sharedBackgroundVisibility(.hidden)
            ToolbarSpacer(.flexible)
            ToolbarItemGroup(placement: .automatic) {
                action(of: item)
                if item.isYours {
                    Button { model.showPickedMenu() } label: { Label("Actions", systemImage: "ellipsis.circle") }
                        .help("Actions")
                }
            }
        }
    }

    @ViewBuilder
    private func action(of item: ManageItem) -> some View {
        switch item.kind {
        case .spot where item.hasUpdate:
            Button("Update") { model.updatePicked() }
                .buttonStyle(.borderedProminent)
        case .spot:
            Button("Open") { model.openSpot(item.id) }
        case .store where !item.isInstalled:
            Button("Get") { model.getPicked() }
                .buttonStyle(.borderedProminent)
        case .store:
            Button("Open") { model.openSpot(item.id) }
        case .page, .account, .row:
            EmptyView()
        }
    }
}
