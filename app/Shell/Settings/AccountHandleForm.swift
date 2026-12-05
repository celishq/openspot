import OpenspotCore
import SwiftUI

struct AccountHandleForm: View {
    let book: SettingsBook
    let signIn: () -> Void
    let how: () -> Void
    @State private var handle = AccountHandle.suggestion(from: NSFullUserName())
    @State private var check: HandleCheck?
    @State private var failure: String?
    @State private var isBusy = false

    var body: some View {
        VStack(spacing: SpotTokens.accountFormGap) {
            VStack(spacing: SpotTokens.settingsUseGap) {
                HStack(spacing: SpotTokens.settingsTitleGap) {
                    Text("@").foregroundStyle(.secondary)
                    TextField("Handle", text: $handle, prompt: Text("yourname"))
                        .labelsHidden()
                        .textFieldStyle(.plain)
                        .disabled(isBusy)
                        .onSubmit(create)
                }
                .font(SpotType.accountField)
                .padding(.horizontal, SpotTokens.accountFieldPadding)
                .frame(height: SpotTokens.accountFieldHeight)
                .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: SpotRoundShape(radius: SpotTokens.accountFieldCorner))
                status
                    .font(SpotType.settingsLine)
                    .frame(height: SpotTokens.accountStatusHeight)
            }
            Button(action: create) {
                Text("Create Account").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.extraLarge)
            .keyboardShortcut(.defaultAction)
            .disabled(check?.canCreate != true || isBusy)
            HStack(spacing: SpotTokens.settingsValueGap) {
                Button("I Already Have an Account…", action: signIn)
                Text("·").foregroundStyle(.tertiary)
                Button("How It Works…", action: how)
            }
            .buttonStyle(.link)
            .font(SpotType.settingsLine)
        }
        .frame(width: SpotTokens.accountFormWidth)
        .padding(.top, SpotTokens.accountFormTop)
        .onChange(of: handle) {
            let typed = AccountHandle.suggestion(from: handle)
            if typed != handle { handle = typed }
            failure = nil
        }
        .task(id: handle) {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            let found = await book.check(handle: handle)
            if !Task.isCancelled { check = found }
        }
    }

    @ViewBuilder
    private var status: some View {
        if isBusy, let handle = check.flatMap(Self.text) {
            HStack(spacing: SpotTokens.settingsUseGap) {
                ProgressView().controlSize(.mini)
                Text("Claiming \(handle)…").foregroundStyle(.secondary)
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

    private static func text(of check: HandleCheck) -> String? {
        switch check {
        case .free(let handle), .taken(let handle), .unknown(let handle): handle
        case .invalid: nil
        }
    }

    private func create() {
        guard check?.canCreate == true, !isBusy else { return }
        let handle = handle
        isBusy = true
        Task {
            defer { isBusy = false }
            failure = await book.makeAccount(handle: handle)
        }
    }
}
