import OpenspotCore
import SwiftUI

struct SettingsSecretField: View {
    let row: SettingRow
    let book: SettingsBook
    @State private var draft = ""
    @State private var isEditing = false
    @State private var isRevealing = false
    @FocusState private var isTyping: Bool

    private static let mask = "••••••••••••"

    var body: some View {
        let isKept = book.value(of: row) != .unset
        HStack(spacing: SpotTokens.pageTrailingGap) {
            if isKept, !isEditing {
                kept
                Button("Edit", action: edit)
                    .fixedSize()
            } else {
                entry(isKept: isKept)
                if isKept {
                    Button("Cancel", action: leave)
                        .fixedSize()
                }
                Button("Save", action: keep)
                    .fixedSize()
                    .disabled(draft.isEmpty)
            }
        }
    }

    private var kept: some View {
        HStack(spacing: SpotTokens.pageTrailingGap) {
            let shown = book.shown[row.item]
            if let shown {
                SettingsShownSecret(value: shown, row: row, book: book)
            } else {
                Text(Self.mask)
                    .font(SpotType.pageSecret)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button(action: reveal) {
                Image(systemName: shown == nil ? "eye" : "eye.slash")
            }
            .buttonStyle(.borderless)
            .disabled(isRevealing)
            .accessibilityLabel(shown == nil ? "Show" : "Hide")
        }
        .padding(.horizontal, SpotTokens.pageTrailingGap)
        .padding(.vertical, SpotTokens.pageSecretInset)
        .frame(width: SpotTokens.pageFieldWidth)
        .frame(minHeight: SpotTokens.pageFieldHeight)
        .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: SpotRoundShape(radius: SpotTokens.pagePhraseCorner))
    }

    private func entry(isKept: Bool) -> some View {
        SecureField("", text: $draft, prompt: Text(isKept ? "New value" : SettingValue.unset.word))
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .frame(width: SpotTokens.pageFieldWidth)
            .focused($isTyping)
            .onAppear { if isEditing { isTyping = true } }
            .onSubmit(keep)
            .onKeyPress(.escape) {
                leave()
                return .handled
            }
            .onKeyPress(.delete) {
                guard draft.isEmpty, isKept else { return .ignored }
                leave()
                Task { await book.remove(row) }
                return .handled
            }
    }

    private func edit() {
        book.hide(secret: row)
        isEditing = true
    }

    private func leave() {
        draft = ""
        isEditing = false
        isTyping = false
    }

    private func keep() {
        guard !draft.isEmpty else { return }
        let value = draft
        leave()
        Task { await book.keep(secret: value, of: row) }
    }

    private func reveal() {
        guard book.shown[row.item] == nil else { return book.hide(secret: row) }
        isRevealing = true
        Task {
            await book.reveal(secret: row)
            isRevealing = false
        }
    }
}
