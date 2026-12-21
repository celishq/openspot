import OpenspotCore
import SwiftUI

struct SettingsListGroup: View {
    let row: SettingRow
    let book: SettingsBook
    let prompts: [String]
    let add: String
    @State private var drafts: [String] = []
    @State private var edits: [String: String] = [:]

    var body: some View {
        let entries = book.entries(of: row)
        let defaults = book.rows.defaults(of: row)
        Section {
            ForEach(entries) { entry in
                if entry.isDefault, entry.id == entries.first?.id, !defaults.isEmpty {
                    defaultLine(defaults)
                } else {
                    line(of: entry)
                }
            }
            HStack(spacing: SpotTokens.pageValueGap) {
                ForEach(prompts.indices, id: \.self) { place in
                    TextField("", text: draft(place), prompt: Text(prompts[place]))
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .onSubmit(keep)
                }
                Button(add, action: keep)
                    .disabled(!isComplete)
            }
        } header: {
            GroupHead(row.title)
        } footer: {
            if let detail = row.detail {
                Text(detail)
                    .font(SpotType.pageLine)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .settingsTarget(row.item, of: book)
    }

    private func line(of entry: SettingsListEntry) -> some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            VStack(alignment: .leading, spacing: SpotTokens.pageLineGap) {
                Text(entry.title).lineLimit(1).truncationMode(.middle)
                if let line = entry.line {
                    Text(line)
                        .font(SpotType.pageLine)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: SpotTokens.pageValueGap)
            if entry.isDefault {
                Text("Default").foregroundStyle(.secondary)
            } else {
                Button(role: .destructive) {
                    Task { await book.remove(entry.text, from: row) }
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(SpotTheme.settingsRemove)
                }
                .buttonStyle(.bordered)
                .tint(SpotTheme.settingsRemove)
                .help("Remove from \(row.title)")
                .accessibilityLabel("Remove \(entry.title) from \(row.title)")
            }
        }
    }

    private func defaultLine(_ defaults: [SettingRow]) -> some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            ForEach(defaults) { server in
                TextField("", text: edit(server), prompt: Text(server.default ?? ""))
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel(server.title)
                    .onSubmit { submit(server) }
            }
            Text("Default").foregroundStyle(.secondary)
        }
    }

    private func edit(_ server: SettingRow) -> Binding<String> {
        Binding(get: { edits[server.item] ?? server.value ?? "" }, set: { edits[server.item] = $0 })
    }

    private func submit(_ server: SettingRow) {
        let value = (edits[server.item] ?? server.value ?? "").trimmingCharacters(in: .whitespaces)
        edits[server.item] = nil
        Task { await book.set(server, to: value) }
    }

    private var words: [String] {
        prompts.indices.map { place in place < drafts.count ? drafts[place].trimmingCharacters(in: .whitespaces) : "" }
    }

    private var isComplete: Bool {
        words.allSatisfy { !$0.isEmpty }
    }

    private func draft(_ place: Int) -> Binding<String> {
        Binding(get: { place < drafts.count ? drafts[place] : "" }, set: { value in
            while drafts.count <= place { drafts.append("") }
            drafts[place] = value
        })
    }

    private func keep() {
        guard isComplete else { return }
        let item = words.joined(separator: " ")
        drafts = []
        Task { await book.add(item, to: row) }
    }
}
