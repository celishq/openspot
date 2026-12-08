import AppKit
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
            if item.isYours {
                ToolbarItem(placement: .automatic) {
                    ManageTabBar(model: model)
                }
                ToolbarItem(placement: .automatic) {
                    Button { model.showPickedMenu(at: SpotSheetWindow.click(NSApp.currentEvent, origin: model.manage.panelOrigin)) } label: { Label("Actions", systemImage: "ellipsis.circle") }
                        .help("Actions")
                }
            }
        }
    }
}
