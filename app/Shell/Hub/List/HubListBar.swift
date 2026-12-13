import OpenspotCore
import SwiftUI

struct HubListBar: View {
    let model: SpotsModel
    @State private var asksLink = false

    var body: some View {
        let hub = model.hub
        HubFootBar {
            add
            HubSearchField(model: model, text: hub.query, focus: hub.searchFocus)
                .padding(.horizontal, SpotTokens.hubRowPadding)
                .frame(height: SpotTokens.glyph)
                .spotGlass(in: Capsule())
            HubViewMenu(model: model)
        }
        .sheet(isPresented: $asksLink) {
            GitHubImportForm(model: model, isShown: $asksLink)
        }
    }

    private var add: some View {
        Menu {
            Button("New Spot…") { model.openNewSpot() }
            Section("Import") {
                Button("Folder or Spot File…") {
                    Task {
                        guard let url = await SpotFolderPick.pick(takesSpots: true) else { return }
                        model.importSpots(from: url)
                    }
                }
                Button("GitHub Repository…") { asksLink = true }
            }
        } label: {
            HubFootLabel(symbol: "plus")
        }
        .fixedSize()
        .accessibilityLabel("Add Spot…")
        .help("Make a spot, or import spots from a folder, a .spot file or a GitHub repository")
    }
}
