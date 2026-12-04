import AppKit
import OpenspotCore
import SwiftUI

extension SettingsView {
    @ViewBuilder
    var accountPage: some View {
        if let account = book.account, account.signedIn {
            signedIn(account)
        } else {
            signedOut
        }
    }

    @ViewBuilder
    private var signedOut: some View {
        title(.hero, AccountChop(account: nil, author: nil, name: {}, claim: {}), "Publish as Yourself", "Your handle names you on every spot you share. No email, no password.") {}
        group(nil) {
            AccountHandleForm(book: book)
        }
        Section {} header: {
            HStack(spacing: SpotTokens.settingsValueGap) {
                Button("I Already Have an Account…") { step = .signIn }
                Text("·").foregroundStyle(.tertiary)
                Button("How It Works…") { step = .how }
            }
            .buttonStyle(.link)
            .frame(maxWidth: .infinity)
            .textCase(nil)
        }
    }

    @ViewBuilder
    private func signedIn(_ account: AccountStatus) -> some View {
        title(.hero, AccountChop(account: account, author: book.author, name: { step = .handle }, claim: { Task { await book.reserve() } }), "", "") {}
        group("Backup") {
            if let sync = account.sync {
                HStack {
                    titled("Keep in iCloud Keychain", "Your other Macs sign in with it.")
                    Spacer(minLength: SpotTokens.settingsValueGap)
                    Toggle("", isOn: Binding(get: { sync }, set: { isOn in act { await $0.sync(isOn) } }))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                }
            }
            if account.sync == true || account.backedUp == true {
                HStack {
                    titled("Recovery words", "12 words bring your account back if iCloud can't.")
                    Spacer(minLength: SpotTokens.settingsValueGap)
                    Button("Show…") { step = .words }
                }
            } else {
                HStack {
                    titled("Save your recovery words", "This Mac is the only place your account lives.")
                    Spacer(minLength: SpotTokens.settingsValueGap)
                    Button("Save Words…") { step = .words }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        Section {
            HStack {
                titled("Sign out", "Removes your account from this Mac.")
                Spacer(minLength: SpotTokens.settingsValueGap)
                Button("Sign Out…") { step = .leave }
            }
        }
        AccountKeySection(npub: account.shortNpub ?? "", copy: { copy(account.npub ?? "") }, replace: { step = .replace })
    }

    private func copy(_ npub: String) {
        try? SpotClipboard().copy(text: npub)
        book.say("Copied your public key")
    }
}
