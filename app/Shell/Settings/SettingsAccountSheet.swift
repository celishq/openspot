import OpenspotCore
import SwiftUI

struct SettingsAccountSheet: View {
    enum Step: String, Identifiable {
        case handle, signIn, words, leave, replace, key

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
        _shown = State(initialValue: step.wrappedValue ?? .handle)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.settingsSheetGap) {
            switch shown {
            case .handle: AccountRenameStep(book: book, step: $step)
            case .signIn: AccountSignInStep(book: book, step: $step)
            case .words: AccountWordsStep(book: book, step: $step)
            case .leave: AccountLeaveStep(book: book, step: $step)
            case .replace: AccountReplaceStep(book: book, step: $step)
            case .key: AccountKeyStep(book: book, step: $step)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .settingsSheet()
        .onChange(of: step) { if let step { shown = step } }
    }
}
