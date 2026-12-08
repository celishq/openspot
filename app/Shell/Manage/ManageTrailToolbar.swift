import AppKit
import OpenspotCore
import SwiftUI

struct ManageTrailToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let manage = model.manage
        ToolbarItemGroup(placement: .navigation) {
            Button { model.goBack() } label: { Label("Back", systemImage: "chevron.left") }
                .toolbarItemLeast()
                .disabled(!manage.canGoBack)
                .keyboardShortcut("[", modifiers: .command)
                .help("Back")
            Button { model.goForward() } label: { Label("Forward", systemImage: "chevron.right") }
                .toolbarItemLeast()
                .disabled(!manage.canGoForward)
                .keyboardShortcut("]", modifiers: .command)
                .help("Forward")
        }
        if let item = manage.pickedItem {
            ToolbarSpacer(.fixed, placement: .navigation)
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
            if let act = item.panelAct {
                ToolbarItem(placement: .automatic) {
                    ManageIconButton(title: act.title, symbol: act.symbol, isOn: false) { model.switchPickedPanel() }
                        .toolbarItemLeast()
                }
            }
            if item.isYours {
                ToolbarItem(placement: .automatic) {
                    ManageTabBar(model: model)
                        .toolbarItemLeast()
                }
                ToolbarItem(placement: .automatic) {
                    Button { model.showPickedMenu(at: SpotSheetWindow.click(NSApp.currentEvent, origin: model.manage.panelOrigin)) } label: { Label("Actions", systemImage: "ellipsis.circle") }
                        .toolbarItemLeast()
                        .help("Actions")
                }
            }
        }
    }
}
