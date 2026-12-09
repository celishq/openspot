import OpenspotCore
import SwiftUI

struct ManageListBar: View {
    let model: SpotsModel

    var body: some View {
        switch model.manage.tab {
        case .store:
            button("Import…", symbol: "square.and.arrow.down", help: "Add a folder of spots to the Store") {
                Task {
                    guard let folder = await SpotFolderPick.pick() else { return }
                    model.importStore(from: folder)
                }
            }
        case .library:
            button("New Spot…", symbol: "plus", help: "Make a spot of your own") { model.openNewSpot() }
        }
    }

    private func button(_ title: String, symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .help(help)
        .padding(SpotTokens.settingsAccountInset)
    }
}
