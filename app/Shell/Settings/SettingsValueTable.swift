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
        VStack(alignment: .leading, spacing: 0) {
            List(selection: $selected) {
                ForEach(values, id: \.self) { value in
                    Text(value)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .tag(value)
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            .frame(height: SpotTokens.pageTableHeight)
            .overlay {
                if values.isEmpty {
                    Text("No Values").foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 0) {
                Button(action: add) {
                    Image(systemName: "plus").frame(width: SpotTokens.pageTableButton, height: SpotTokens.pageTableButton)
                }
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityLabel("Add Value")
                Divider().frame(height: SpotTokens.pageTableButton)
                Button {
                    guard let value = selected else { return }
                    selected = nil
                    Task { await book.remove(value, from: row) }
                } label: {
                    Image(systemName: "minus").frame(width: SpotTokens.pageTableButton, height: SpotTokens.pageTableButton)
                }
                .disabled(selected == nil)
                .accessibilityLabel("Remove Value")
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
            .buttonStyle(.borderless)
        }
    }

    private func add() {
        let value = draft.trimmingCharacters(in: .whitespaces)
        guard !value.isEmpty else { return }
        draft = ""
        Task { await book.add(value, to: row) }
    }
}
