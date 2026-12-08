import OpenspotCore
import SwiftUI

struct ManageToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let manage = model.manage
        if manage.choice.count < 2, manage.installed.contains(where: \.hasUpdate) {
            ToolbarItem(placement: .primaryAction) {
                Button("Update All") { model.updateAll() }
                    .fixedSize()
            }
        }
    }
}
