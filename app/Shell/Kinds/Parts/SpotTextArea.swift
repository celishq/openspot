import OpenspotCore
import SwiftUI

struct SpotTextArea: View {
    let text: String
    var caretLine: Int?
    let onSet: (String) -> Void
    @State private var typed = ""
    @State private var selection: TextSelection?

    var body: some View {
        editor
            .scrollContentBackground(.hidden)
            .onAppear { take(text) }
            .onChange(of: text) { _, new in if new != typed { take(new) } }
            .onChange(of: typed) { _, new in if new != text { onSet(new) } }
    }

    @ViewBuilder
    private var editor: some View {
        if caretLine == nil {
            TextEditor(text: $typed)
        } else {
            TextEditor(text: $typed, selection: $selection)
        }
    }

    private func take(_ next: String) {
        typed = next
        if let caretLine { selection = TextSelection(insertionPoint: SpotPart.end(ofLine: caretLine, in: next)) }
    }
}
