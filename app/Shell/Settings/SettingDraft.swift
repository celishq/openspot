import OpenspotCore
import SwiftUI

struct SettingDraft: ViewModifier {
    let item: String
    let isTyping: FocusState<Bool>.Binding
    let save: (String) -> Void
    @Environment(SettingDrafts.self) private var drafts

    func body(content: Content) -> some View {
        content
            .labelsHidden()
            .focused(isTyping)
            .onSubmit { isTyping.wrappedValue = false }
            .onChange(of: isTyping.wrappedValue) {
                guard !isTyping.wrappedValue, let typed = drafts.texts[item] else { return }
                drafts.texts[item] = nil
                save(typed)
            }
            .onKeyPress(.escape) {
                if drafts.texts[item] != nil { drafts.texts[item] = nil }
                isTyping.wrappedValue = false
                return .handled
            }
    }
}
