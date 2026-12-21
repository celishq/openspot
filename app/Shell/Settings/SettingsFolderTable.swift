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
        SettingsTable(selected: $selected, add: "Add \(pick.noun)", remove: "Remove \(pick.noun)", onAdd: add) { path in
            Task { await book.remove(path, from: row) }
        } rows: {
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
        } empty: {
            if paths.isEmpty {
                Text("No \(pick.noun)s").foregroundStyle(.secondary)
            }
        } field: {
            EmptyView()
        }
    }

    private func add() {
        let pick = row.pick
        Task {
            let files = pick.types.compactMap { UTType($0) } + pick.endings.compactMap { UTType(filenameExtension: $0) }
            guard let folder = await SpotFolderPick.pick(files: files, in: pick.start.map { URL(fileURLWithPath: $0) }) else { return }
            await book.add(folder.path, to: row)
        }
    }
}
