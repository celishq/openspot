import AppKit
import OpenspotCore
import SwiftUI

struct HubPickedActions: View {
    let model: SpotsModel

    var body: some View {
        Button { model.showPickedMenu(at: SpotSheetWindow.click(NSApp.currentEvent, origin: model.hub.panelOrigin)) } label: { Label("Actions", systemImage: "ellipsis") }
            .help("Actions")
            .disabled(model.hub.opening != nil || model.hub.pickedItem?.isYours != true)
    }
}
