import OpenspotCore
import SwiftUI

struct LibraryListToggle: View {
    let model: SpotsModel

    var body: some View {
        let words = model.library.isListShown ? "Hide Sidebar" : "Show Sidebar"
        Button { model.showList(!model.library.isListShown) } label: { LibraryFootButton(symbol: "sidebar.left") }
            .buttonStyle(.plain)
            .help(words)
            .accessibilityLabel(words)
    }
}
