import OpenspotCore
import SwiftUI

struct LibraryListBar: View {
    let model: SpotsModel
    @State private var asksLink = false

    var body: some View {
        let library = model.library
        HStack {
            add(in: library.tab)
            LibrarySearchField(model: model, text: library.query, focus: library.searchFocus)
            LibraryViewMenu(model: model)
                .menuStyle(.button)
                .menuIndicator(.hidden)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .padding(SpotTokens.settingsAccountInset)
        .sheet(isPresented: $asksLink) {
            if let store = model.libraryStore { StoreLinkForm(store: store, isShown: $asksLink) }
        }
    }

    @ViewBuilder
    private func add(in tab: LibraryTab) -> some View {
        switch tab {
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
                Label("Import…", systemImage: "plus")
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Add spots from a folder, a .spot file or a GitHub repository")
        case .library:
            Button { model.openNewSpot() } label: { Label("New Spot…", systemImage: "plus") }
                .help("Make a spot of your own")
        }
    }
}
