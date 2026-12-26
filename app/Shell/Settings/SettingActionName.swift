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
                .textFieldStyle(.roundedBorder)
                .frame(width: SpotTokens.pageFieldWidth)
                .modifier(SettingDraft(item: row.item, isTyping: $isTyping) { typed in Task { await book.rename(row, to: typed.trimmingCharacters(in: .whitespaces)) } })
                .task { isTyping = true }
        }
    }
}
