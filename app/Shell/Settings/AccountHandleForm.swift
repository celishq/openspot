import OpenspotCore
import SwiftUI

struct AccountHandleForm: View {
    let book: SettingsBook
    let signIn: () -> Void
    let how: () -> Void
    private let suggestion = AccountHandle.suggestion(from: NSFullUserName())
    @State private var typed = ""
    @State private var key: AccountKey?
    @State private var domain: String?
    @State private var check: HandleCheck?
    @State private var failure: String?
    @State private var isBusy = false

    private var handle: String {
        typed.isEmpty ? suggestion : typed
    }

    var body: some View {
        VStack(spacing: SpotTokens.settingsPagePadding) {
            AccountCard(key: key?.account, handle: handle.isEmpty ? "yourname" : handle, isDraft: typed.isEmpty) {
                Text(domain ?? " ")
            } actions: {
                EmptyView()
            }
            VStack(spacing: SpotTokens.settingsUseGap) {
                HStack(spacing: SpotTokens.settingsUseGap) {
                    Text("Choose your handle").font(SpotType.settingsTitle)
                    Button(action: how) { Image(systemName: "info.circle") }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                        .help("How your account works")
                }
                Text("It's how people see you on the spots you share.")
                    .foregroundStyle(.secondary)
            }
            VStack(spacing: SpotTokens.settingsUseGap) {
                field
                status
                    .font(SpotType.settingsLine)
                    .frame(height: SpotTokens.settingsBadge)
            }
            VStack(spacing: SpotTokens.settingsValueGap) {
                Button(action: create) {
                    Text("Create Account").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.extraLarge)
                .keyboardShortcut(.defaultAction)
                .disabled(check?.canCreate != true || isBusy || key == nil)
                Button("Sign in with your recovery words", action: signIn)
                    .buttonStyle(.link)
                    .foregroundStyle(SpotTheme.accent)
                    .font(SpotType.settingsLine)
            }
        }
        .frame(width: SpotTokens.accountCardWidth)
        .frame(maxWidth: .infinity)
        .padding(.top, SpotTokens.settingsPagePadding)
        .onChange(of: typed) {
            let cleaned = AccountHandle.suggestion(from: typed)
            if cleaned != typed { typed = cleaned }
            failure = nil
        }
        .task {
            domain = book.readHandleDomain()
            key = await Task.detached(priority: .userInitiated) { try? AccountKey.make() }.value
        }
        .task(id: handle) {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            let found = await book.check(handle: handle)
            if !Task.isCancelled { check = found }
        }
    }

    private var field: some View {
        HStack(spacing: SpotTokens.settingsTitleGap) {
            Text("@").foregroundStyle(.secondary)
            TextField("Handle", text: $typed, prompt: Text(suggestion.isEmpty ? "yourname" : suggestion))
                .labelsHidden()
                .textFieldStyle(.plain)
                .disabled(isBusy)
                .onSubmit(create)
            if let domain {
                Text("@\(domain)").foregroundStyle(.tertiary)
            }
        }
        .font(SpotType.accountField)
        .padding(.horizontal, SpotTokens.settingsValueGap)
        .frame(height: SpotTokens.accountFieldHeight)
        .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: SpotRoundShape(radius: SpotTokens.settingsCorner))
    }

    @ViewBuilder
    private var status: some View {
        if isBusy {
            HStack(spacing: SpotTokens.settingsUseGap) {
                ProgressView().controlSize(.mini)
                Text("Claiming @\(handle)…").foregroundStyle(.secondary)
            }
        } else if let failure {
            Label(failure, systemImage: "xmark.circle.fill").foregroundStyle(SpotTheme.settingsClash)
        } else if let check {
            Label(check.line, systemImage: Self.symbol(of: check)).foregroundStyle(SpotTheme.settingsTone(check.tone))
        }
    }

    private static func symbol(of check: HandleCheck) -> String {
        switch check {
        case .free: "checkmark.circle.fill"
        case .taken: "xmark.circle.fill"
        case .unknown: "icloud.slash"
        case .invalid: "info.circle"
        }
    }

    private func create() {
        guard check?.canCreate == true, !isBusy, let key else { return }
        let handle = handle
        isBusy = true
        Task {
            defer { isBusy = false }
            failure = await book.makeAccount(handle: handle, key: key)
        }
    }
}
