import OpenspotCore
import SwiftUI

struct SettingsContextMenuPage: SettingsPageView {
    let model: SpotsModel

    var body: some View {
        Group {
            title(of: .contextMenu)
            SettingsContextMenu(model: model, orders: model.contextMenuOrders)
        }
    }
}
