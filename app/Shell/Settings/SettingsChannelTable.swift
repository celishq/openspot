import OpenspotCore
import SwiftUI

struct SettingsChannelTable: View {
    let row: SettingRow
    let book: SettingsBook
    @State private var selected: String?

    var body: some View {
        let picked = book.items(of: row)
        let channels = book.channels
        VStack(alignment: .leading, spacing: SpotTokens.pageTrailingGap) {
            SettingsTable(selected: $selected, add: nil, remove: "Remove Channel", onAdd: {}) { id in
                Task { await book.remove(id, from: row) }
            } rows: {
                ForEach(picked, id: \.self) { id in
                    Text(channels.first { $0.id == id }?.name ?? "Removed channel").lineLimit(1).tag(id)
                }
            } empty: {
                if picked.isEmpty {
                    Button("Add a Channel") { make() }
                }
            } field: {
                Divider().frame(height: SpotTokens.pageTableButton)
                Menu("Add") {
                    ForEach(channels.filter { !picked.contains($0.id) }) { channel in
                        Button(channel.name) { Task { await book.add(channel.id, to: row) } }
                    }
                    Divider()
                    Button("New Channel") { make() }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .padding(.horizontal, SpotTokens.pageTrailingGap)
            }
            if let line = sendLine {
                Text(line)
                    .font(SpotType.pageLine)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var sendLine: String? {
        guard book.sendsOut(row.spot) else { return nil }
        return "\(row.name) can send what comes to these channels to other servers."
    }

    private func make() {
        Task { await book.addChannel(named: row.name, to: row) }
    }
}
