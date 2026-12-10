import OpenspotCore
import SwiftUI

struct LibraryTrailButtons: View {
    let model: SpotsModel

    var body: some View {
        let library = model.library
        HStack {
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
