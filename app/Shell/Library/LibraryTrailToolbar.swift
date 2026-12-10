import OpenspotCore
import SwiftUI

struct LibraryTrailToolbar: ToolbarContent {
    let model: SpotsModel

    var body: some ToolbarContent {
        let library = model.library
        ToolbarItemGroup(placement: .navigation) {
            Button { model.goBack() } label: { Label("Back", systemImage: "chevron.left") }
                .disabled(!library.canGoBack)
                .keyboardShortcut("[", modifiers: .command)
                .help("Back")
            Button { model.goForward() } label: { Label("Forward", systemImage: "chevron.right") }
                .disabled(!library.canGoForward)
                .keyboardShortcut("]", modifiers: .command)
                .help("Forward")
        }
        ToolbarSpacer(.fixed, placement: .navigation)
        ToolbarItem(placement: .navigation) {
            LibraryPickedName(model: model)
        }
        .sharedBackgroundVisibility(.hidden)
        ToolbarSpacer(.flexible)
        ToolbarItem(placement: .automatic) {
            LibraryPickedActions(model: model)
        }
    }
}
