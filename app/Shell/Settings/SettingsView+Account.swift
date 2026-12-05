import AppKit
import OpenspotCore
import SwiftUI

extension SettingsView {
    @ViewBuilder
    var accountPage: some View {
        if let account = book.account, account.signedIn {
            signedIn(account)
        } else {
            Section {} header: {
                AccountHandleForm(book: book, signIn: { step = .signIn }, how: { step = .how })
                    .textCase(nil)
                    .foregroundStyle(.primary)
            }
        }
    }

    @ViewBuilder
    private func signedIn(_ account: AccountStatus) -> some View {
        Section {} header: {
            AccountCard(key: account.id, chop: book.author?.chop ?? .plain, handle: account.handle.flatMap { AccountHandle($0)?.name } ?? "yourname", isDraft: account.handle == nil, width: nil) {
                mark(account)
                if let since = account.sinceLine { Text(since) }
            } actions: {
                Menu {
                    Button("Copy Public Key") { copy(account.npub ?? "") }
                    Button("Key Details…") { step = .key }
                    Button(account.handle == nil ? "Add Handle…" : "Change Handle…") { step = .handle }
                    Divider()
                    Button("Replace Key…") { step = .replace }
                } label: {
                    Image(systemName: "ellipsis.circle").font(SpotType.settingsChevron)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("More for your account")
            }
            .padding(.horizontal, -SpotTokens.pageTileBleed)
            .padding(.bottom, SpotTokens.settingsHeadingGap)
            .textCase(nil)
            .foregroundStyle(.primary)
        }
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
                    titled("Recovery words", "They bring your account back if iCloud can't.")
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
        Section {} header: {
            Button("Sign Out…") { step = .leave }
                .textCase(nil)
                .foregroundStyle(.primary)
        }
    }

    @ViewBuilder
    private func mark(_ account: AccountStatus) -> some View {
        if let mark = book.author?.confirmedMark {
            Text(mark).foregroundStyle(SpotTheme.settingsDone)
        } else if account.claimed == false {
            HStack(spacing: SpotTokens.settingsUseGap) {
                Text("Not claimed yet").foregroundStyle(SpotTheme.settingsLate)
                Button("Try Now") { Task { await book.reserve() } }.buttonStyle(.link).foregroundStyle(SpotTheme.accent)
            }
            .help("Openspot claims your handle again each time it starts.")
        } else if let domain = account.handle.flatMap({ AccountHandle($0)?.domain }) {
            Text(domain)
        }
    }

    private func copy(_ npub: String) {
        try? SpotClipboard().copy(text: npub)
        book.say("Copied your public key")
    }
}
