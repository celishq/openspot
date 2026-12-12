import OpenspotCore
import SwiftUI

struct LibrarySideToggle: View {
    let model: SpotsModel
    let edge: HorizontalEdge

    var body: some View {
        let library = model.library
        let isList = edge == .leading
        let isShown = isList ? library.isListShown : library.isPaneShown
        let words = "\(isShown ? "Hide" : "Show") \(isList ? "Sidebar" : "Panel")"
        Button {
            if isList { model.showList(!isShown) } else { model.togglePane() }
        } label: {
            LibraryFootLabel(symbol: isList ? "sidebar.left" : "sidebar.right")
        }
        .buttonStyle(.plain)
        .help(words)
        .accessibilityLabel(words)
    }
}
