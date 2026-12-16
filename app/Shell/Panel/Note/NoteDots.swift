import OpenspotCore
import SwiftUI

struct NoteDots: View {
    let model: SpotsModel

    var body: some View {
        let stack = model.notes.stack
        HStack(spacing: 0) {
            ForEach(Array(stack.notes.enumerated()), id: \.element.id) { place, note in
                Button { model.showNote(note.id) } label: {
                    Circle()
                        .fill(SpotTheme.ink.opacity(place == stack.index ? 1 : SpotTheme.noteDotDim))
                        .frame(width: SpotTokens.noteDot, height: SpotTokens.noteDot)
                        .frame(width: SpotTokens.noteDots, height: SpotTokens.noteDots)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Note \(place + 1) of \(stack.notes.count)")
                .accessibilityAddTraits(place == stack.index ? .isSelected : [])
            }
        }
        .background(SpotTheme.cornerFill, in: Capsule())
    }
}
