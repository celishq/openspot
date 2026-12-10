import AppKit
import OpenspotCore
import SwiftUI

struct LibraryPickedActions: View {
    let model: SpotsModel

    var body: some View {
        Button { model.showPickedMenu(at: SpotSheetWindow.click(NSApp.currentEvent, origin: model.library.panelOrigin)) } label: { Label("Actions", systemImage: "ellipsis.circle") }
            .help("Actions")
            .disabled(model.library.pickedItem?.isYours != true)
    }
}
