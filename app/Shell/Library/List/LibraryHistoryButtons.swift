import OpenspotCore
import SwiftUI

struct LibraryHistoryButtons: View {
    let model: SpotsModel

    var body: some View {
        let library = model.library
        Group {
            Button { model.goBack() } label: { Label("Back", systemImage: "chevron.left") }
                .disabled(!library.canGoBack)
                .keyboardShortcut("[", modifiers: .command)
                .help("Back")
            Button { model.goForward() } label: { Label("Forward", systemImage: "chevron.right") }
                .disabled(!library.canGoForward)
                .keyboardShortcut("]", modifiers: .command)
                .help("Forward")
        }
        .labelStyle(.iconOnly)
    }
}
