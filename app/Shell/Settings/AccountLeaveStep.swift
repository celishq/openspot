import OpenspotCore
import SwiftUI

struct AccountLeaveStep: AccountStep {
    let book: SettingsBook
    @Binding var step: SettingsAccountSheet.Step?

    var body: some View {
        let account = book.account
        let place = account?.sync == true ? "all your Macs" : "this Mac"
        let isSaved = account?.backedUp == true || account?.sync == true
        title("Sign out of your account?", "It leaves \(place)." + (isSaved ? " Your 12 words sign you in again." : ""))
        if !isSaved {
            HStack {
                RemarkLine(remark: Remark("You haven't saved its words", symbol: "exclamationmark.triangle", tone: .bad))
                Spacer()
                Button("Show My Words…") { step = .words }
            }
        }
        HStack(spacing: SpotTokens.settingsRowGap) {
            Spacer()
            Button("Cancel") { step = nil }
                .keyboardShortcut(.cancelAction)
            Button("Sign Out", role: .destructive) {
                step = nil
                Task { await book.signOut() }
            }
            .keyboardShortcut(.defaultAction)
        }
        .controlSize(.large)
        .padding(.top, SpotTokens.settingsSheetTop)
    }
}
