import OpenspotCore
import SwiftUI

struct LibraryListToggle: View {
    let model: SpotsModel

    var body: some View {
        let words = model.library.isListShown ? "Hide Sidebar" : "Show Sidebar"
        Button { model.showList(!model.library.isListShown) } label: { Label(words, systemImage: "sidebar.left") }
            .labelStyle(.iconOnly)
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .help(words)
            .accessibilityLabel(words)
    }
}
