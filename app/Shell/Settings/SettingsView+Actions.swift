import OpenspotCore
import SwiftUI

extension SettingsView {
    @ViewBuilder
    func actionsGroup(of standing: SpotStanding, hasPanel: Bool) -> some View {
        let rows = book.rows.actionRows(of: standing.id)
        let commands = book.rows.commandRows(of: standing.id, hasPanel: hasPanel)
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
                title(of: row)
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

    @ViewBuilder
    private func title(of row: SettingRow) -> some View {
        if drafts[row.item] == nil {
            Button(row.title) { drafts[row.item] = row.title }
                .buttonStyle(.plain)
                .lineLimit(1)
                .pointerStyle(.horizontalText)
                .help("Rename \(row.title)")
        } else {
            TextField("", text: name(of: row))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .frame(width: SpotTokens.pageFieldWidth)
                .focused($field, equals: row.item)
                .task { field = row.item }
                .onSubmit { field = nil }
                .onKeyPress(.escape) {
                    drafts[row.item] = nil
                    field = nil
                    return .handled
                }
                .onChange(of: field == row.item) { _, isTyping in
                    if !isTyping { rename(row) }
                }
        }
    }

    private func name(of row: SettingRow) -> Binding<String> {
        Binding(get: { drafts[row.item] ?? row.title }, set: { drafts[row.item] = $0 })
    }

    private func rename(_ row: SettingRow) {
        guard let words = drafts[row.item]?.trimmingCharacters(in: .whitespaces) else { return }
        drafts[row.item] = nil
        act { await $0.rename(row, to: words) }
    }
}
