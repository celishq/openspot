import OpenspotCore
import SwiftUI

struct ManageInspector: View {
    let model: SpotsModel
    let drawsGlass: Bool

    var body: some View {
        let manage = model.manage
        if manage.opened != nil {
            ManageDetails(model: model, drawsGlass: drawsGlass)
        } else if let item = manage.pickedItem {
            SettingsView(model: model, inspected: item)
                .environment(\.spotDrawsGlass, drawsGlass)
        } else {
            Text("No spot selected")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
