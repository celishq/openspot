import OpenspotCore
import SwiftUI

struct LibraryListBar: View {
    let model: SpotsModel
    @State private var asksLink = false

    var body: some View {
        switch model.library.tab {
        case .store:
            Menu {
                Button("Folder or Spot File…") {
                    Task {
                        guard let url = await SpotFolderPick.pick(takesSpots: true) else { return }
                        model.importSpots(from: url)
                    }
                }
                Button("GitHub Repository…") { asksLink = true }
            } label: {
                Label("Import…", systemImage: "square.and.arrow.down")
                    .foregroundStyle(.secondary)
            }
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .menuIndicator(.hidden)
            .fixedSize()
            .frame(maxWidth: .infinity, alignment: .leading)
            .help("Add spots from a folder, a .spot file or a GitHub repository")
            .padding(SpotTokens.settingsAccountInset)
            .sheet(isPresented: $asksLink) {
                if let store = model.libraryStore { StoreLinkForm(store: store, isShown: $asksLink) }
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
