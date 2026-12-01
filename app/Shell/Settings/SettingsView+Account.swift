import AppKit
import OpenspotCore
import SwiftUI

extension SettingsView {
    var accountPage: some View {
        let account = book.account
        let isIn = account?.signedIn == true
        return Group {
            title(.hero, AccountChop(account: isIn ? account : nil, author: book.author, name: { step = .handle }, reserve: { Task { await book.reserve() } }) { copy(account?.npub ?? "") }, "", "") {}
            group(nil) {
                HStack {
                    Text(AccountStatus.line).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: SpotTokens.settingsValueGap)
                    Button("How It Works…") { step = .how }
                }
            }
            if let account, isIn {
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
                    HStack {
                        titled("Recovery words", "12 words bring your key back on any Mac.")
                        Spacer(minLength: SpotTokens.settingsValueGap)
                        saved(account)
                        Button("Show My Words…") { step = .words }
                    }
                    HStack {
                        titled("Replace key", "When your key may have leaked. Your words make the next one, and your account stays.")
                        Spacer(minLength: SpotTokens.settingsValueGap)
                        Button("Replace Key…") { step = .replace }
                    }
                }
                Section {
                    HStack {
                        titled("Sign out", "Removes your key from this Mac.")
                        Spacer(minLength: SpotTokens.settingsValueGap)
                        Button("Sign Out…") { step = .leave }
                    }
                }
            } else {
                group("Sign In") {
                    HStack {
                        titled("New key", "Openspot makes a key for you, with 12 words that bring it back.")
                        Spacer(minLength: SpotTokens.settingsValueGap)
                        Button("Create a New Key…") { step = .handle }
                            .buttonStyle(.borderedProminent)
                    }
                    HStack {
                        titled("Your own key", "Sign in with your 12 words or an nsec.")
                        Spacer(minLength: SpotTokens.settingsValueGap)
                        Button("Use My Own Key…") { step = .signIn }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func saved(_ account: AccountStatus) -> some View {
        if account.backedUp == true {
            Text("Saved").foregroundStyle(SpotTheme.settingsDone)
        } else if account.sync == true {
            Text("In iCloud Keychain").foregroundStyle(.secondary)
        } else {
            Text("Not saved yet").foregroundStyle(SpotTheme.settingsLate)
        }
    }

    private func copy(_ npub: String) {
        try? SpotClipboard().copy(text: npub)
        book.say("Copied your key")
    }
}
