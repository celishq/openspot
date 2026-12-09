import AppKit
import OpenspotCore
import SwiftUI

struct ManagePickedActions: View {
    let model: SpotsModel

    var body: some View {
        Button { model.showPickedMenu(at: SpotSheetWindow.click(NSApp.currentEvent, origin: model.manage.panelOrigin)) } label: { Label("Actions", systemImage: "ellipsis.circle") }
            .help("Actions")
            .disabled(model.manage.pickedItem?.isYours != true)
    }
}
