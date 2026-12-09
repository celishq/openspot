import OpenspotCore
import SwiftUI

struct ManageToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        if let words = model.manage.updateAll {
            ToolbarItem(placement: .primaryAction) {
                Button(words) { model.updateAll() }
                    .fixedSize()
            }
        }
    }
}
