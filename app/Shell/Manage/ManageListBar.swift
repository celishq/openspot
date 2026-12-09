import OpenspotCore
import SwiftUI

struct ManageListBar: View {
    let model: SpotsModel
    @State private var asksLink = false
    @State private var link = ""

    var body: some View {
        switch model.manage.tab {
        case .store:
            Menu {
                Button("Folder or Spot File…") {
                    Task {
                        guard let url = await SpotFolderPick.pick(takesSpots: true) else { return }
                        model.importSpots(from: url)
                    }
                }
                Button("GitHub Link…") { asksLink = true }
            } label: {
                Label("Import…", systemImage: "square.and.arrow.down")
                    .foregroundStyle(.secondary)
            }
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .menuIndicator(.hidden)
            .fixedSize()
            .frame(maxWidth: .infinity, alignment: .leading)
            .help("Add spots from a folder, a .spot file or a GitHub link")
            .padding(SpotTokens.settingsAccountInset)
            .alert("Import from GitHub", isPresented: $asksLink) {
                TextField("github.com/owner/repo", text: $link)
                Button("Cancel", role: .cancel) { link = "" }
                Button("Import") {
                    let given = link
                    link = ""
                    model.importSpots(link: given)
                }
            } message: {
                Text("A link to a repository adds its spots to the Store. A link to one spot opens it, so you can review it before you get it.")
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
