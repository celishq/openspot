import OpenspotCore
import SwiftUI

struct AccountKeyStep: AccountStep {
    let book: SettingsBook
    @Binding var step: SettingsAccountSheet.Step?

    var body: some View {
        title("Your key", "It signs each spot you share. Others check your spots against its public half.")
        HStack {
            Text(book.account?.shortNpub ?? "")
                .font(.body.monospaced())
                .textSelection(.enabled)
            Spacer(minLength: SpotTokens.pageValueGap)
            Button("Copy") { book.copyPublicKey() }
        }
        .padding(SpotTokens.pagePhrasePadding)
        .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: SpotRoundShape(radius: SpotTokens.pagePhraseCorner))
        buttons(leading: { Button("Replace Key…") { step = .replace } }, cancel: nil) {
            Button("Close") { step = nil }
        }
    }
}
