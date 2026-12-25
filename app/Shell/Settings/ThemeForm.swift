import OpenspotCore
import SwiftUI

struct ThemeForm: View {
    let book: SettingsBook
    @Binding var wish: ThemeWish

    var body: some View {
        Dialog(title: "Make a theme", line: "Describe the look you want. Copy the prompt, and give it to your coding agent.", symbol: SettingsPage.Section.look.symbol, color: SpotTheme.settings(.look)) {
            TextField("Warm colours, round corners, clear glass", text: $wish.words, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(SpotTokens.pageWishLines, reservesSpace: true)
                .onChange(of: wish.words) { wish.isCopied = false }
        } buttons: {
            Button("Cancel") { wish.isAsked = false }
                .keyboardShortcut(.cancelAction)
            Button(wish.isCopied ? "✓ Copied" : "Copy Prompt") { copyThemePrompt() }
                .dialogMain(key: .init(.return, modifiers: .command))
        }
    }

    private func copyThemePrompt() {
        let words = wish.words
        Task {
            guard let prompt = await book.themePrompt(words: words) else { return }
            try? SpotClipboard().copy(text: prompt)
            wish.isCopied = true
        }
    }
}
