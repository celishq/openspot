import OpenspotCore
import SwiftUI

extension SettingsView {
    var contextMenuPage: some View {
        Group {
            title(of: .contextMenu)
            SettingsContextMenu(model: model, orders: model.contextMenuOrders, type: $contextType)
        }
    }
}
