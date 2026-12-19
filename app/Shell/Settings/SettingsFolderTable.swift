import OpenspotCore
import SwiftUI
import UniformTypeIdentifiers

struct SettingsFolderTable: View {
    let row: SettingRow
    let book: SettingsBook
    @State private var selected: String?

    var body: some View {
        let paths = book.items(of: row)
        let pick = row.pick
        VStack(alignment: .leading, spacing: 0) {
            List(selection: $selected) {
                ForEach(paths, id: \.self) { path in
                    HStack(spacing: SpotTokens.pageTrailingGap) {
                        if pick.isApps {
                            SpotItemIcon(icon: .file(path), size: SpotTokens.listIconSize)
                        } else {
                            Image(systemName: "folder.fill")
                                .foregroundStyle(.tint)
                        }
                        Text(pick.name(of: path))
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
                    Text("No \(pick.noun)s").foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 0) {
                Button {
                    Task {
                        let files = pick.types.compactMap { UTType($0) } + pick.endings.compactMap { UTType(filenameExtension: $0) }
                        guard let folder = await SpotFolderPick.pick(files: files, in: pick.start.map { URL(fileURLWithPath: $0) }) else { return }
                        await book.add(folder.path, to: row)
                    }
                } label: {
                    Image(systemName: "plus").frame(width: SpotTokens.pageTableButton, height: SpotTokens.pageTableButton)
                }
                .accessibilityLabel("Add \(pick.noun)")
                Divider().frame(height: SpotTokens.pageTableButton)
                Button {
                    guard let path = selected else { return }
                    selected = nil
                    Task { await book.remove(path, from: row) }
                } label: {
                    Image(systemName: "minus").frame(width: SpotTokens.pageTableButton, height: SpotTokens.pageTableButton)
                }
                .disabled(selected == nil)
                .accessibilityLabel("Remove \(pick.noun)")
            }
            .buttonStyle(.borderless)
        }
    }
}
