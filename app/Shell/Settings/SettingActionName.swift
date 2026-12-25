import OpenspotCore
import SwiftUI

struct SettingActionName: View {
    let row: SettingRow
    let book: SettingsBook
    @Environment(SettingDrafts.self) private var drafts
    @FocusState private var isTyping: Bool

    var body: some View {
        if drafts.texts[row.item] == nil {
            Button(row.title) { drafts.texts[row.item] = row.title }
                .buttonStyle(.plain)
                .lineLimit(1)
                .pointerStyle(.horizontalText)
                .help("Rename \(row.title)")
        } else {
            TextField("", text: Binding(get: { drafts.texts[row.item] ?? row.title }, set: { drafts.texts[row.item] = $0 }))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .frame(width: SpotTokens.pageFieldWidth)
                .focused($isTyping)
                .task { isTyping = true }
                .onSubmit { isTyping = false }
                .onKeyPress(.escape) {
                    drafts.texts[row.item] = nil
                    isTyping = false
                    return .handled
                }
                .onChange(of: isTyping) {
                    if !isTyping { rename() }
                }
        }
    }

    private func rename() {
        guard let words = drafts.texts[row.item]?.trimmingCharacters(in: .whitespaces) else { return }
        drafts.texts[row.item] = nil
        Task { await book.rename(row, to: words) }
    }
}
