import OpenspotCore
import SwiftUI

struct HubItemPage: View {
    let model: SpotsModel

    var body: some View {
        if let item = model.hub.pickedItem {
            SettingsView(model: model, inspected: item)
        }
    }
}
