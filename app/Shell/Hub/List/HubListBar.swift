import OpenspotCore
import SwiftUI

struct HubListBar: View {
    let model: SpotsModel
    @State private var asksLink = false

    var body: some View {
        let hub = model.hub
        HubFootBar {
            add(in: hub.tab)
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

    @ViewBuilder
    private func add(in tab: HubTab) -> some View {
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
                HubFootLabel(symbol: "plus")
            }
            .fixedSize()
            .accessibilityLabel("Import…")
            .help("Import spots from a folder, a .spot file or a GitHub repository")
        case .library:
            Button { model.openNewSpot() } label: { HubFootLabel(symbol: "plus") }
                .help("Make a spot of your own")
                .accessibilityLabel("New Spot…")
        }
    }
}
