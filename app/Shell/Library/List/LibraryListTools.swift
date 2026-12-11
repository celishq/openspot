import OpenspotCore
import SwiftUI

struct LibraryListTools: View {
    let model: SpotsModel

    var body: some View {
        HStack {
            LibraryTabSegments(model: model)
            Spacer()
            LibraryViewMenu(model: model)
                .menuStyle(.button)
                .buttonStyle(.borderless)
                .fixedSize()
        }
        .padding(SpotTokens.settingsAccountInset)
    }
}
