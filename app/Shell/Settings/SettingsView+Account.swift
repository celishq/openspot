import OpenspotCore
import SwiftUI

extension SettingsView {
    @ViewBuilder
    var accountPage: some View {
        if let account = book.account, account.signedIn {
            if book.isAuthorSettled {
                signedIn(account)
            } else {
                bare {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: SpotTokens.accountCardHeight)
                }
            }
        } else {
            bare {
                AccountHandleForm(book: book, signIn: { step = .signIn }, how: { step = .how })
            }
        }
    }

    @ViewBuilder
    private func signedIn(_ account: AccountStatus) -> some View {
        bare {
            AccountCard(key: account.id, chop: book.author?.chop ?? .plain) {
                Text("@\(account.handle.flatMap { AccountHandle($0)?.name } ?? "yourname")")
                    .foregroundStyle(account.handle == nil ? .secondary : .primary)
                    .lineLimit(1)
                    .minimumScaleFactor(SpotType.leastValueScale)
            } lines: {
                mark(account)
                if let since = account.sinceLine { Text(since) }
            } actions: {
                menu(account)
            }
            .padding(.horizontal, -SpotTokens.pageTileBleed)
            .padding(.bottom, SpotTokens.settingsHeadingGap)
        }
        group("Backup") {
            if let sync = account.sync {
                setting("Keep in iCloud Keychain", "Your other Macs sign in with it.") {
                    Toggle("", isOn: Binding(get: { sync }, set: { isOn in act { await $0.sync(isOn) } }))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                }
            }
            if account.sync == true || account.backedUp == true {
                setting("Recovery words", "They bring your account back if iCloud can't.") {
                    Button("Show…") { step = .words }
                }
            } else {
                setting("Save your recovery words", "This Mac is the only place your account lives.") {
                    Button("Save Words…") { step = .words }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private func menu(_ account: AccountStatus) -> some View {
        Menu {
            Button("Copy Public Key") { book.copyPublicKey() }
            Button("Key Details…") { step = .key }
            Button(account.handle == nil ? "Add Handle…" : "Change Handle…") { step = .handle }
            Button("Replace Key…") { step = .replace }
            Divider()
            Button("Sign Out…", role: .destructive) { step = .leave }
        } label: {
            Image(systemName: "ellipsis.circle").font(SpotType.settingsTitle)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Your key, your handle and Sign Out")
    }

    @ViewBuilder
    private func mark(_ account: AccountStatus) -> some View {
        if let mark = book.author?.confirmedMark {
            Text(mark).foregroundStyle(SpotTheme.settingsDone)
        } else if account.claimed == false {
            HStack(spacing: SpotTokens.settingsUseGap) {
                Text("Not claimed yet").foregroundStyle(SpotTheme.settingsLate)
                Button("Try Now") { Task { await book.claim() } }.buttonStyle(.link).foregroundStyle(Color.accentColor)
            }
            .help("Openspot claims your handle again each time it starts.")
        } else if let domain = account.handle.flatMap({ AccountHandle($0)?.domain }) {
            Text(domain)
        }
    }
}
