import OpenspotCore
import SwiftUI

extension SettingsView {
    var contextMenuPage: some View {
        Group {
            title(of: .contextMenu)
            SettingsContextMenu(model: model, orders: model.contextMenuOrders, look: book.looks.first(where: \.isUsed), wallpaper: blurredWallpaper, type: $contextType)
        }
    }
}
