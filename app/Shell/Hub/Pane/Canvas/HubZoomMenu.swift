import OpenspotCore
import SwiftUI

struct HubZoomMenu: View {
    let model: SpotsModel

    var body: some View {
        let zoom = model.hub.pane.canvas.zoom
        Menu {
            Picker("Zoom", selection: Binding(get: { zoom }, set: { model.zoomCanvas($0) })) {
                ForEach(HubZoom.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            HubFootLabel(title: zoom.name, isMenu: true)
        }
        .help("Zoom")
        .accessibilityLabel("Zoom")
    }
}
