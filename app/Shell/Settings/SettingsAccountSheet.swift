import OpenspotCore
import SwiftUI

struct SettingsAccountSheet: View {
    enum Step: String, Identifiable {
        case how, handle, signIn, words, leave, replace, key

        var id: Self {
            self
        }
    }

    let book: SettingsBook
    @Binding var step: Step?
    @State private var shown: Step

    init(book: SettingsBook, step: Binding<Step?>) {
        self.book = book
        _step = step
        _shown = State(initialValue: step.wrappedValue ?? .how)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.settingsSheetGap) {
            switch shown {
            case .how: SettingsExplainer(title: "How your account works", line: "Openspot signs each spot you publish. There is no email, password or server.", facts: AccountStatus.about) { step = nil }
            case .handle: AccountRenameStep(book: book, step: $step)
            case .signIn: AccountSignInStep(book: book, step: $step)
            case .words: AccountWordsStep(book: book, step: $step)
            case .leave: AccountLeaveStep(book: book, step: $step)
            case .replace: AccountReplaceStep(book: book, step: $step)
            case .key: AccountKeyStep(book: book, step: $step)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(SpotTokens.settingsSheetPadding)
        .frame(width: SpotTokens.settingsSheetWidth, alignment: .leading)
        .onChange(of: step) { if let step { shown = step } }
    }
}
