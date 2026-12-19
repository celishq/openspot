import OpenspotCore
import SwiftUI
import UniformTypeIdentifiers

struct SettingsFolderTable: View {
    let row: SettingRow
    let book: SettingsBook
    @State private var selected: String?

    private static let app = "app"

    var body: some View {
        let paths = book.items(of: row)
        let takesApps = row.takes?.contains(Self.app) == true
        VStack(alignment: .leading, spacing: 0) {
            List(selection: $selected) {
                ForEach(paths, id: \.self) { path in
                    HStack(spacing: SpotTokens.pageTrailingGap) {
                        if takesApps {
                            SpotItemIcon(icon: .file(path), size: SpotTokens.listIconSize)
                        } else {
                            Image(systemName: "folder.fill")
                                .foregroundStyle(.tint)
                        }
                        Text(takesApps ? ((path as NSString).lastPathComponent as NSString).deletingPathExtension : (path as NSString).lastPathComponent)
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
                    Text(takesApps ? "No Apps" : "No Folders").foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 0) {
                Button {
                    Task {
                        let files = (row.takes ?? []).compactMap { UTType(filenameExtension: $0) }
                        guard let folder = await SpotFolderPick.pick(files: files, in: takesApps ? URL(fileURLWithPath: "/Applications") : nil) else { return }
                        await book.add(folder.path, to: row)
                    }
                } label: {
                    Image(systemName: "plus").frame(width: SpotTokens.pageTableButton, height: SpotTokens.pageTableButton)
                }
                .accessibilityLabel(takesApps ? "Add App" : "Add Folder")
                Divider().frame(height: SpotTokens.pageTableButton)
                Button {
                    guard let path = selected else { return }
                    selected = nil
                    Task { await book.remove(path, from: row) }
                } label: {
                    Image(systemName: "minus").frame(width: SpotTokens.pageTableButton, height: SpotTokens.pageTableButton)
                }
                .disabled(selected == nil)
                .accessibilityLabel(takesApps ? "Remove App" : "Remove Folder")
            }
            .buttonStyle(.borderless)
        }
    }
}
