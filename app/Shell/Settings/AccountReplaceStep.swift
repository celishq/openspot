import OpenspotCore
import SwiftUI

struct AccountReplaceStep: AccountStep {
    let book: SettingsBook
    @Binding var step: SettingsAccountSheet.Step?
    @State private var phrase = ""
    @State private var failure: String?

    var body: some View {
        title("Replace your key", "Type your 12 words. They make your next key, and your account, its handle and its spots stay yours.")
        PhraseField(phrase: $phrase)
            .onChange(of: phrase) { failure = nil }
        if let failure {
            RemarkLine(remark: Remark(failure, symbol: "xmark.circle.fill", tone: .bad))
        }
        buttons {
            Button("Replace Key", action: replace)
                .disabled(!AccountPhrase(phrase).canSignIn)
        }
    }

    private func replace() {
        let typed = phrase
        Task {
            if let failure = await book.replaceKey(typed) {
                self.failure = failure
            } else {
                step = nil
            }
        }
    }
}
