import OpenspotCore
import SwiftUI

struct AccountRenameStep: AccountStep {
    let book: SettingsBook
    @Binding var step: SettingsAccountSheet.Step?
    @State private var handle = ""
    @State private var failure: String?
    @State private var isBusy = false

    var body: some View {
        title("Change your handle", "Openspot claims the new handle before your spots use it.")
        TextField("Handle", text: $handle, prompt: Text("yourname"))
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .onSubmit(save)
            .onChange(of: handle) { failure = nil }
            .task { if handle.isEmpty, let own = book.account?.handle.flatMap({ AccountHandle($0)?.name }) ?? book.readSignedHandle() { handle = own } }
        if let failure {
            RemarkLine(remark: Remark(failure, symbol: "xmark.circle.fill", tone: .bad))
        }
        buttons {
            if isBusy { ProgressView().controlSize(.small) }
            Button("Save", action: save)
                .disabled(handle.isEmpty || isBusy)
        }
    }

    private func save() {
        guard !handle.isEmpty, !isBusy else { return }
        let handle = handle
        isBusy = true
        Task {
            defer { isBusy = false }
            if let failure = await book.name(account: handle) {
                self.failure = failure
            } else {
                step = nil
            }
        }
    }
}
