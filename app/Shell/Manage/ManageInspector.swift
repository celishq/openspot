import OpenspotCore
import SwiftUI

struct ManageInspector: View {
    let model: SpotsModel
    let drawsGlass: Bool

    var body: some View {
        Group {
            if model.manage.choice.count > 1 {
                ManageChoicePage(model: model)
            } else if model.manage.pickedItem != nil {
                ManageDetails(model: model, drawsGlass: drawsGlass)
            } else {
                ManageOverviewPage(model: model)
            }
        }
        .overlay { ManageHideDrop(manage: model.manage) }
    }
}
