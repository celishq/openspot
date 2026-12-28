import OpenspotCore
import SwiftUI

struct FloatButtons: View {
    let model: SpotsModel
    let id: String

    static var width: CGFloat {
        2 * SpotTokens.glyph + SpotTokens.rowGap
    }

    var body: some View {
        let isPinned = model.isPinned(float: id)
        HStack(spacing: 0) {
            if model.runsByID[id]?.panel?.holdsParts == true, let words = model.peekWords(of: id, in: .float) {
                button("sidebar.right", words, help: "\(words) (⌘P)") { model.togglePeek(of: id, in: .float) }
            }
            button(isPinned ? "pin.fill" : "pin", isPinned ? "Unpin" : "Pin", help: isPinned ? "Unpin" : "Keep above other windows") { model.togglePin(ofFloat: id) }
        }
        .padding(.trailing, SpotTokens.rowGap)
        .frame(width: Self.width, alignment: .trailing)
        .frame(maxHeight: .infinity)
    }

    private func button(_ symbol: String, _ label: String, help: String, act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: symbol)
                .frame(width: SpotTokens.glyph, height: SpotTokens.glyph)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .controlSize(.large)
        .accessibilityLabel(label)
        .help(help)
    }
}
