import OpenspotCore
import SwiftUI

struct ManageInspector: View {
    let model: SpotsModel
    let drawsGlass: Bool

    var body: some View {
        if model.manage.pickedItem != nil {
            ManageDetails(model: model, drawsGlass: drawsGlass)
        } else {
            Text("No spot selected")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
