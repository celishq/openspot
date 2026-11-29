import OpenspotCore
import SwiftUI

struct StoreAddSheet: View {
    let store: Store
    @Binding var isShown: Bool
    @State private var link = ""

    var body: some View {
        StoreSheet(title: "Add a store", line: "A store is a folder of spots, such as one a friend shares with you, or a GitHub repository. Openspot lists its spots beside your own.") {
            TextField("github.com/celishq/openspot/tree/main/examples", text: $link)
                .textFieldStyle(.roundedBorder)
                .onSubmit(addLink)
            VStack(alignment: .leading, spacing: SpotTokens.settingsRowGap) {
                fact("Each spot in it is a .spot folder", "folder")
                fact("A link takes each .spot folder of the repository, or of its folder", "globe")
                fact("Install copies a spot into your spots", "square.and.arrow.down")
                fact("Your copy never changes under you", "lock")
                fact("Updates install only when you approve them", "arrow.triangle.2.circlepath")
                fact("Remove the store, and your spots stay", "trash")
            }
        } buttons: {
            Spacer(minLength: 0)
            Button("Cancel") { isShown = false }
                .keyboardShortcut(.cancelAction)
            if link.isEmpty {
                Button("Choose Folder…") {
                    Task {
                        guard let folder = await SpotFolderPick.pick() else { return }
                        isShown = false
                        await store.addSource(folder)
                    }
                }
                .keyboardShortcut(.defaultAction)
            } else {
                Button("Add", action: addLink)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private func addLink() {
        guard !link.isEmpty else { return }
        let text = link
        isShown = false
        Task { await store.addSource(link: text) }
    }

    private func fact(_ text: String, _ symbol: String) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(.secondary)
                .frame(width: SpotTokens.storeMarkerWidth)
        }
    }
}
