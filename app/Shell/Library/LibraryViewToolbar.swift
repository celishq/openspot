import OpenspotCore
import SwiftUI

struct LibraryViewToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        ToolbarSpacer(.flexible)
        ToolbarItem(placement: .automatic) {
            LibraryViewMenu(model: model)
        }
        .hidden(!model.library.isListShown)
    }
}
