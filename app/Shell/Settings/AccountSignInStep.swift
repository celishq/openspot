import OpenspotCore
import SwiftUI

struct AccountSignInStep: AccountStep {
    let book: SettingsBook
    @Binding var step: SettingsAccountSheet.Step?
    @State private var phrase = ""
    @State private var handle = ""
    @State private var found: String?
    @State private var isLooking = false
    @State private var failure: String?
    @State private var isBusy = false

    var body: some View {
        let remark = book.remark(of: phrase)
        let opens = remark?.detail != nil
        title("Sign In", "Type the 12 recovery words of your account.")
        PhraseField(phrase: $phrase)
            .onChange(of: phrase) { failure = nil }
            .task(id: phrase) {
                isLooking = true
                found = await book.handle(of: phrase)
                isLooking = false
            }
        if let failure {
            RemarkLine(remark: Remark(failure, symbol: "xmark.circle.fill", tone: .bad))
        } else if opens, isLooking {
            RemarkLine(remark: Remark("Looking up your handle…", symbol: "magnifyingglass"))
        } else if opens, let found {
            RemarkLine(remark: Remark("Signs in as \(found)", symbol: "checkmark.circle", tone: .good))
        } else if opens {
            TextField("Handle", text: $handle, prompt: Text("Your handle, such as yourname"))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
        } else if let remark {
            RemarkLine(remark: remark)
        }
        buttons {
            if isBusy { ProgressView().controlSize(.small) }
            Button(found.map { "Sign In as \($0)" } ?? "Sign In", action: signIn)
                .disabled(!opens || isBusy || isLooking)
        }
    }

    private func signIn() {
        let typed = phrase, handle = found ?? handle
        isBusy = true
        Task {
            defer { isBusy = false }
            if let failure = await book.signIn(typed, handle: handle) {
                self.failure = failure
            } else {
                step = nil
                book.say("Signed in")
            }
        }
    }
}
