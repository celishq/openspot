import OpenspotCore
import SwiftUI

struct AccountHandleForm: View {
    let book: SettingsBook
    let signIn: () -> Void
    @State private var draft: AccountDraft?
    @FocusState private var isTyping: Bool
    @State private var isHowShown = false

    init(book: SettingsBook, signIn: @escaping () -> Void) {
        self.book = book
        self.signIn = signIn
        _draft = State(initialValue: book.draft())
    }

    var body: some View {
        Group {
            if let draft { form(draft) }
        }
        .frame(maxWidth: .infinity)
        .task { await draft?.prepare() }
    }

    private func form(_ draft: AccountDraft) -> some View {
        VStack(spacing: SpotTokens.settingsPagePadding) {
            VStack(spacing: SpotTokens.settingsUseGap) {
                HStack(spacing: SpotTokens.settingsUseGap) {
                    Text("Choose your handle").font(SpotType.settingsTitle)
                    Button { isHowShown.toggle() } label: { Image(systemName: "info.circle") }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                        .help("How Your Account Works")
                        .accessibilityLabel("How Your Account Works")
                        .popover(isPresented: $isHowShown, arrowEdge: .bottom) {
                            SettingsExplainer(symbol: "person.badge.key", color: SpotTheme.settings(.general), title: "How Your Account Works", line: "Openspot signs each spot you publish. There is no email, password or server.", facts: AccountStatus.about)
                                .fixedSize(horizontal: false, vertical: true)
                                .settingsSheet()
                        }
                }
                Text("It's how people see you on the spots you share.")
                    .foregroundStyle(.secondary)
            }
            AccountCard(key: draft.key?.account, isFocused: isTyping) {
                HStack(spacing: 0) {
                    Text("@").foregroundStyle(.secondary)
                    TextField("Handle", text: Binding(get: { draft.typed }, set: { draft.type($0) }), prompt: Text(draft.suggestion.isEmpty ? "yourname" : draft.suggestion))
                        .labelsHidden()
                        .textFieldStyle(.plain)
                        .fixedSize()
                        .focused($isTyping)
                        .disabled(draft.isBusy)
                        .onSubmit { create(draft) }
                }
                .overlay(alignment: .trailing) { mark(draft).offset(x: SpotTokens.settingsBadge + SpotTokens.settingsUseGap) }
            } lines: {
                line(draft)
            } actions: {
                EmptyView()
            }
            VStack(spacing: SpotTokens.settingsValueGap) {
                Button { create(draft) } label: {
                    Text("Create Account").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.extraLarge)
                .keyboardShortcut(.defaultAction)
                .disabled(!draft.canCreate)
                Button("Sign in with your recovery words", action: signIn)
                    .buttonStyle(.link)
                    .foregroundStyle(Color.accentColor)
                    .font(SpotType.settingsLine)
            }
        }
        .frame(width: SpotTokens.accountCardWidth)
        .padding(.top, SpotTokens.settingsPagePadding)
        .task(id: draft.handle) {
            try? await Task.sleep(for: SpotTokens.accountCheckPause)
            guard !Task.isCancelled else { return }
            await draft.checkHandle()
        }
    }

    @ViewBuilder
    private func mark(_ draft: AccountDraft) -> some View {
        if draft.isBusy {
            ProgressView().controlSize(.small)
        } else if let remark = draft.remark, let symbol = remark.symbol, remark.tone != .quiet {
            Image(systemName: symbol).font(SpotType.settingsLine).foregroundStyle(SpotTheme.settingsTone(remark.tone))
        }
    }

    @ViewBuilder
    private func line(_ draft: AccountDraft) -> some View {
        if let remark = draft.remark, remark.tone != .good {
            Text(remark.text).foregroundStyle(SpotTheme.settingsTone(remark.tone))
        } else {
            Text(draft.domain ?? "Your handle")
        }
    }

    private func create(_ draft: AccountDraft) {
        Task {
            if await draft.create() { await book.read() }
        }
    }
}
