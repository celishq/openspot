import OpenspotCore
import SwiftUI

struct SpotTextArea: View {
    let text: String
    let onSet: (String) -> Void
    var caretLine: Int?

    init(text: String, caretLine: Int? = nil, onSet: @escaping (String) -> Void) {
        self.text = text
        self.caretLine = caretLine
        self.onSet = onSet
    }

    var body: some View {
        MacTextArea(source: .value(text, onSet), caretLine: caretLine)
    }
}
