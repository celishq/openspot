import OpenspotCore
import SwiftUI

struct LibraryPaneToggle: View {
    let model: SpotsModel

    var body: some View {
        let words = model.manage.isPaneShown ? "Hide Panel" : "Show Panel"
        Button { withAnimation(SpotMotion.move) { model.togglePane() } } label: { Label(words, systemImage: "sidebar.right") }
            .help(words)
            .accessibilityLabel(words)
    }
}
