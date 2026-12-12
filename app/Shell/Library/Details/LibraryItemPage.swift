import OpenspotCore
import SwiftUI

struct LibraryItemPage: View {
    let model: SpotsModel

    var body: some View {
        if let item = model.library.pickedItem {
            Group {
                switch item.kind {
                case .page, .account, .row, .spot:
                    SettingsView(model: model, inspected: item)
                case .store:
                    LibraryStorePage(model: model, item: item)
                }
            }
        }
    }
}
