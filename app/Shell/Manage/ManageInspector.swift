import OpenspotCore
import SwiftUI

struct ManageInspector: View {
    let model: SpotsModel
    let drawsGlass: Bool

    var body: some View {
        if let item = model.manage.pickedItem {
            SettingsView(model: model, inspected: item)
                .environment(\.spotDrawsGlass, drawsGlass)
        } else {
            Text("No spot selected")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
