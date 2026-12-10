import OpenspotCore
import SwiftUI

struct LibraryTabToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        ToolbarItem {
            LibraryTabSegments(model: model)
        }
        .hidden(!model.library.isListShown)
    }
}
