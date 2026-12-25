import OpenspotCore
import SwiftUI

struct HubItemPage: View {
    let model: SpotsModel

    var body: some View {
        if let item = model.hub.pageItem {
            SettingsView(model: model, inspected: item)
        }
    }
}
