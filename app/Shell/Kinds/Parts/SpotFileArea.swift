import OpenspotCore
import SwiftUI

struct SpotFileArea: View {
    let file: TextFile?
    let placeholder: String?
    let caretLine: Int?
    let isReadOnly: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            MacTextArea(source: .file(file, isReadOnly: isReadOnly), caretLine: caretLine)
                .padding(.horizontal, -SpotTokens.editorInset)
            if let words {
                Text(words)
                    .foregroundStyle(SpotTheme.ink.opacity(SpotTheme.secondary))
                    .allowsHitTesting(false)
            }
        }
    }

    private var words: String? {
        switch file?.phase {
        case .failed(let words): words
        case .ready: file?.isEmpty == true ? placeholder : nil
        case .loading, nil: nil
        }
    }
}
