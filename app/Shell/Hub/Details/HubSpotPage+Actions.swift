import OpenspotCore
import SwiftUI

extension HubSpotPage {
    @ViewBuilder
    var actions: some View {
        let rows = book.rows.actionRows(of: standing.id)
        let commands = book.rows.commandRows(of: standing.id, hasPanel: item.place?.hasPanelSwitch == true)
        let changer = standing.spot.changer
        if changer != nil || !rows.isEmpty || !commands.isEmpty {
            group("Actions") {
                ForEach(commands) { keyLine($0) }
                ForEach(rows) { actionLine($0, opens: changer != nil) }
                if let changer {
                    Button(changer.title ?? "") { model.change(action: nil, of: standing.id) }
                }
            }
        }
    }

    private func actionLine(_ row: SettingRow, opens: Bool) -> some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            Button { model.change(action: row, of: row.spot) } label: { rowTile(row) }
                .buttonStyle(.plain)
                .disabled(!opens)
                .help("Change \(row.title)")
                .accessibilityLabel("Change \(row.title)")
            VStack(alignment: .leading, spacing: SpotTokens.pageLineGap) {
                SettingActionName(row: row, book: book)
                if let note = book.rows.keyNote(of: row.item) {
                    Text(note)
                        .font(SpotType.pageLine)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: SpotTokens.pageTrailingGap)
            keycaps(row)
            Button { act { await $0.drop(row) } } label: {
                Image(systemName: "minus.circle")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Remove \(row.title)")
            .accessibilityLabel("Remove \(row.title)")
        }
        .settingsTarget(row.item, of: book)
    }
}
