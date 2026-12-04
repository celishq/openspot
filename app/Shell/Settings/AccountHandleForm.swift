import OpenspotCore
import SwiftUI

struct AccountHandleForm: View {
    let book: SettingsBook
    @State private var handle = AccountHandle.suggestion(from: NSFullUserName())
    @State private var check: HandleCheck?
    @State private var failure: String?
    @State private var isBusy = false

    var body: some View {
        VStack(spacing: SpotTokens.settingsUseGap) {
            TextField("Handle", text: $handle, prompt: Text("yourname"))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .controlSize(.large)
                .disabled(isBusy)
                .onSubmit(create)
            status
                .font(SpotType.settingsLine)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Create Account", action: create)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .disabled(check?.canCreate != true || isBusy)
                .padding(.top, SpotTokens.settingsTitleGap)
        }
        .padding(.vertical, SpotTokens.settingsTitleGap)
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
                ProgressView().controlSize(.small)
                Text("Claiming \(handle)…").foregroundStyle(.secondary)
            }
        } else if let failure {
            Text(failure).foregroundStyle(SpotTheme.settingsClash)
        } else if let check {
            Text(check.line).foregroundStyle(SpotTheme.settingsTone(check.tone))
        } else {
            Text(" ")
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
