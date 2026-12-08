import OpenspotCore
import SwiftUI

struct ManageImportRow: View {
    let model: SpotsModel

    var body: some View {
        Button {
            Task {
                guard let folder = await SpotFolderPick.pick() else { return }
                model.importStore(from: folder)
            }
        } label: {
            Label {
                Text("Import…")
            } icon: {
                Image(systemName: "square.and.arrow.down.on.square")
                    .foregroundStyle(SpotTheme.accent)
                    .frame(width: SpotTokens.manageListIcon)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Add a folder of spots to the Store")
        .accessibilityLabel("Import")
    }
}
