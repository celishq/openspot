import OpenspotCore
import SwiftUI

struct StoreFolderForm: View {
    let store: Store
    @Binding var isShown: Bool
    let back: () -> Void
    @State private var failure: String?

    var body: some View {
        StoreSheet(title: "Add a folder", line: "A folder of .spot folders, such as one a friend shares with you.") {
            VStack(alignment: .leading, spacing: SpotTokens.settingsRowGap) {
                StoreFact(text: "Each spot in it is a .spot folder", symbol: "folder")
                StoreFact(text: "Install copies a spot into your spots", symbol: "square.and.arrow.down")
                StoreFact(text: "Your copy never changes under you", symbol: "lock")
                StoreFact(text: "Updates install only when you approve them", symbol: "arrow.triangle.2.circlepath")
                StoreFact(text: "Remove the store, and your spots stay", symbol: "trash")
            }
            if let failure {
                Text(failure)
                    .foregroundStyle(SpotTheme.settingsLate)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } buttons: {
            Button("Back", action: back)
            Spacer(minLength: 0)
            Button("Cancel") { isShown = false }
                .keyboardShortcut(.cancelAction)
            Button("Choose Folder…") {
                Task {
                    guard let folder = await SpotFolderPick.pick() else { return }
                    failure = await store.addSource(folder.path)
                    if failure == nil { isShown = false }
                }
            }
            .keyboardShortcut(.defaultAction)
        }
    }
}
