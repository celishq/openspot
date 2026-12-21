import OpenspotCore
import SwiftUI

struct SettingsValueTable: View {
    let row: SettingRow
    let book: SettingsBook
    @State private var selected: String?
    @State private var draft = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        let values = book.items(of: row)
        SettingsTable(selected: $selected, add: "Add Value", canAdd: !draft.trimmingCharacters(in: .whitespaces).isEmpty, remove: "Remove Value", canRemove: !isTyping, onAdd: add) { value in
            Task { await book.remove(value, from: row) }
        } rows: {
            ForEach(values, id: \.self) { value in
                Text(value)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .tag(value)
            }
        } empty: {
            if values.isEmpty {
                Text("No Values").foregroundStyle(.secondary)
            }
        } field: {
            Divider().frame(height: SpotTokens.pageTableButton)
            TextField("", text: $draft, prompt: Text(row.default ?? "Add a value"))
                .textFieldStyle(.plain)
                .padding(.horizontal, SpotTokens.pageTrailingGap)
                .focused($isTyping)
                .onSubmit(add)
                .onKeyPress(.escape) {
                    draft = ""
                    isTyping = false
                    return .handled
                }
        }
    }

    private func add() {
        let value = draft.trimmingCharacters(in: .whitespaces)
        guard !value.isEmpty else { return }
        draft = ""
        Task { await book.add(value, to: row) }
    }
}
