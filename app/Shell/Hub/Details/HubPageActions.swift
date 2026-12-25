import AppKit
import OpenspotCore
import SwiftUI

struct HubPageActions: View {
    let model: SpotsModel

    var body: some View {
        Button { model.showPageMenu(at: HubWindow.click(NSApp.currentEvent, origin: model.hub.panelOrigin)) } label: { Label("Actions", systemImage: "ellipsis") }
            .help("Actions")
            .disabled(model.hub.opening != nil || model.hub.pageItem?.isYours != true)
    }
}
