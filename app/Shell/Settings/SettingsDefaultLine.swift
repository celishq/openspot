import OpenspotCore
import SwiftUI

struct SettingsDefaultLine: View {
    let servers: [SettingRow]
    let book: SettingsBook
    @State private var edits: [String: String] = [:]

    var body: some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            ForEach(servers) { server in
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
}
