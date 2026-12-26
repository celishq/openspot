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
            .labelsHidden()
            .focused($isTyping)
            .onSubmit { isTyping = false }
            .onChange(of: isTyping) {
                if !isTyping, let typed = drafts.texts[row.item] { submit(typed) }
            }
            .onKeyPress(.escape) {
                if drafts.texts[row.item] != nil { drafts.texts[row.item] = nil }
                isTyping = false
                return .handled
            }
    }

    private var draft: Binding<String> {
        Binding(get: { drafts.texts[row.item] ?? row.value ?? "" }, set: { drafts.texts[row.item] = row.draft($0) })
    }

    private func submit(_ value: String) {
        drafts.texts[row.item] = nil
        Task { await book.set(row, to: value) }
    }
}
