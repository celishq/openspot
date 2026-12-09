import OpenspotCore
import SwiftUI

struct ManageUpdateAll: View {
    let model: SpotsModel

    var body: some View {
        Button("Update All") { model.updateAll() }
            .buttonStyle(.link)
            .foregroundStyle(SpotTheme.accent)
            .fixedSize()
    }
}
