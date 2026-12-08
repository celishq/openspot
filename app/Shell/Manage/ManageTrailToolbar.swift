import OpenspotCore
import SwiftUI

struct ManageTrailToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let manage = model.manage
        ToolbarItemGroup(placement: .navigation) {
            Button { model.goBack() } label: { Label("Back", systemImage: "chevron.left") }
                .disabled(!manage.canGoBack)
                .keyboardShortcut("[", modifiers: .command)
                .help("Back")
            Button { model.goForward() } label: { Label("Forward", systemImage: "chevron.right") }
                .disabled(!manage.canGoForward)
                .keyboardShortcut("]", modifiers: .command)
                .help("Forward")
        }
    }
}
