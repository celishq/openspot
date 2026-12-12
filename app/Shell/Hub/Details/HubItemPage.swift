import OpenspotCore
import SwiftUI

struct HubItemPage: View {
    let model: SpotsModel

    var body: some View {
        if let item = model.hub.pickedItem {
            Group {
                switch item.kind {
                case .page, .account, .row, .spot:
                    SettingsView(model: model, inspected: item)
                case .store:
                    HubStorePage(model: model, item: item)
                }
            }
        }
    }
}
