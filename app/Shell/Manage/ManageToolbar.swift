import OpenspotCore
import SwiftUI

struct ManageToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let manage = model.manage
        let choice = manage.choice
        if choice.count > 1 {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Add to Panel") { model.addChosenToPanel() }
                    .fixedSize()
                    .disabled(!choice.adds)
                Button("Remove from Panel") { model.removeChosenFromPanel() }
                    .fixedSize()
                    .disabled(!choice.removes)
                if choice.trashes {
                    Button("Move to Trash") { model.trashChosen() }
                        .fixedSize()
                }
            }
        } else if manage.installed.contains(where: \.hasUpdate) {
            ToolbarItem(placement: .primaryAction) {
                Button("Update All") { model.updateAll() }
                    .fixedSize()
            }
        }
    }
}
