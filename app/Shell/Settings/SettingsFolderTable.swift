import OpenspotCore
import SwiftUI

struct SettingsFolderTable: View {
    let row: SettingRow
    let book: SettingsBook
    @State private var selected: String?

    var body: some View {
        let paths = book.items(of: row)
        VStack(alignment: .leading, spacing: 0) {
            List(selection: $selected) {
                ForEach(paths, id: \.self) { path in
                    HStack(spacing: SpotTokens.pageTrailingGap) {
                        Image(systemName: "folder.fill")
                            .foregroundStyle(.tint)
                        Text((path as NSString).lastPathComponent)
                        Spacer(minLength: SpotTokens.pageTrailingGap)
                        Text((path as NSString).abbreviatingWithTildeInPath)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .tag(path)
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            .frame(height: SpotTokens.pageTableHeight)
            .overlay {
                if paths.isEmpty {
                    Text("No Folders").foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 0) {
                Button {
                    Task {
                        guard let folder = await SpotFolderPick.pick() else { return }
                        await book.add(folder.path, to: row)
                    }
                } label: {
                    Image(systemName: "plus").frame(width: SpotTokens.pageTableButton, height: SpotTokens.pageTableButton)
                }
                .accessibilityLabel("Add Folder")
                Divider().frame(height: SpotTokens.pageTableButton)
                Button {
                    guard let path = selected else { return }
                    selected = nil
                    Task { await book.remove(path, from: row) }
                } label: {
                    Image(systemName: "minus").frame(width: SpotTokens.pageTableButton, height: SpotTokens.pageTableButton)
                }
                .disabled(selected == nil)
                .accessibilityLabel("Remove Folder")
            }
            .buttonStyle(.borderless)
        }
    }
}
