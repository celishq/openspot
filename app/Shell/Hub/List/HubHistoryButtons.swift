import OpenspotCore
import SwiftUI

struct HubHistoryButtons: View {
    let model: SpotsModel

    var body: some View {
        let hub = model.hub
        Group {
            Button { model.goBack() } label: { Label("Back", systemImage: "chevron.left") }
                .disabled(!model.canGoBack)
                .keyboardShortcut("[", modifiers: .command)
                .help("Back")
            Button { model.goForward() } label: { Label("Forward", systemImage: "chevron.right") }
                .disabled(!hub.canGoForward)
                .keyboardShortcut("]", modifiers: .command)
                .help("Forward")
        }
        .labelStyle(.iconOnly)
    }
}
