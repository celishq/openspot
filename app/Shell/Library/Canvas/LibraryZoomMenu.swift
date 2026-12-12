import OpenspotCore
import SwiftUI

struct LibraryZoomMenu: View {
    let model: SpotsModel

    var body: some View {
        let zoom = model.library.canvas.zoom
        Menu {
            Picker("Zoom", selection: Binding(get: { zoom }, set: { model.zoomCanvas($0) })) {
                ForEach(LibraryZoom.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            LibraryFootButton(title: zoom.name, isMenu: true)
        }
        .help("Zoom")
        .accessibilityLabel("Zoom")
    }
}
