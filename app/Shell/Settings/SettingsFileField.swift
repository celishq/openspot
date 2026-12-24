import OpenspotCore
import SwiftUI

struct SettingsFileField: View {
    let row: SettingRow
    let book: SettingsBook

    var body: some View {
        let path = book.value(of: row).text
        HStack(spacing: SpotTokens.pageValueGap) {
            Text(path.isEmpty ? SettingValue.unset.word : row.pick.name(of: path))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .help((path as NSString).abbreviatingWithTildeInPath)
            if row.value != nil, !path.isEmpty {
                Button { Task { await book.remove(row) } } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help("Remove the \(row.pick.noun.lowercased())")
            }
            Button("Choose…") { choose(from: path) }
                .fixedSize()
                .accessibilityLabel("Choose \(row.title)")
        }
        .frame(maxWidth: SpotTokens.pageFieldWidth, alignment: .trailing)
    }

    private func choose(from path: String) {
        Task {
            guard let file = await SpotFolderPick.pick(row.pick, at: path.isEmpty ? nil : path) else { return }
            await book.set(row, to: file.path)
        }
    }
}
