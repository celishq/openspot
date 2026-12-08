import OpenspotCore
import SwiftUI

struct LibraryPaneToggle: View {
    let model: SpotsModel

    var body: some View {
        let words = model.manage.isPaneShown ? "Hide Panel" : "Show Panel"
        ManageIconButton(title: words, symbol: "rectangle.righthalf.inset.filled", isOn: false) { model.togglePane() }
            .toolbarItemLeast()
    }
}
