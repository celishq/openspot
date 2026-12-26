import OpenspotCore
import SwiftUI

struct SettingTextField: View {
    let row: SettingRow
    let book: SettingsBook
    let isBoxed: Bool
    @Environment(SettingDrafts.self) private var drafts
    @FocusState private var isTyping: Bool

    var body: some View {
        if isBoxed {
            field
                .textFieldStyle(.plain)
                .padding(.horizontal, SpotTokens.pageTrailingGap)
                .frame(width: SpotTokens.pageOpenFieldWidth, height: SpotTokens.pageRecordHeight)
                .modifier(SettingsControlBox(isActive: isTyping))
        } else {
            field
                .textFieldStyle(.roundedBorder)
                .frame(width: SpotTokens.pageFieldWidth)
        }
    }

    private var field: some View {
        TextField("", text: draft, prompt: Text(row.default ?? SettingValue.unset.word))
            .modifier(SettingDraft(item: row.item, isTyping: $isTyping) { typed in Task { await book.set(row, to: typed) } })
    }

    private var draft: Binding<String> {
        Binding(get: { drafts.texts[row.item] ?? row.value ?? "" }, set: { drafts.texts[row.item] = row.draft($0) })
    }
}
