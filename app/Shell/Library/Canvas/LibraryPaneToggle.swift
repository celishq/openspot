import OpenspotCore
import SwiftUI

struct LibraryPaneToggle: View {
    let model: SpotsModel

    var body: some View {
        let words = model.library.isPaneShown ? "Hide Panel" : "Show Panel"
        Button { model.togglePane() } label: { Label(words, systemImage: "sidebar.right") }
            .help(words)
            .accessibilityLabel(words)
    }
}
