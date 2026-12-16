import OpenspotCore
import SwiftUI

struct NoteStackView: View {
    let model: SpotsModel
    @State private var isHovered = false

    var body: some View {
        let stack = model.notes.stack
        let size = model.notePlace.size
        let edge = SurfaceEdge(card: size)
        let shape = SpotRoundShape(edge)
        let width = SpotTokens.width(columns: size.columns)
        ZStack(alignment: .topLeading) {
            ForEach(Array(stack.notes.enumerated()), id: \.element.id) { place, note in
                let isCurrent = place == stack.index
                NoteFace(model: model, note: note, isCurrent: isCurrent)
                    .offset(x: CGFloat(place - stack.index) * width)
                    .allowsHitTesting(isCurrent)
                    .accessibilityHidden(!isCurrent)
                    .transition(.opacity)
            }
        }
        .frame(width: width, height: SpotTokens.height(rows: size.rows), alignment: .topLeading)
        .clipShape(shape)
        .environment(\.spotSurfaceEdge, edge)
        .modifier(NoteRing(model: model, shape: shape))
        .modifier(SpotGlass(shape: shape))
        .contentShape(shape)
        .onTapGesture { model.openNote() }
        .overlay(alignment: .topLeading) {
            if let shown = stack.shown {
                SpotCornerButton(symbol: "xmark", label: shown.isNews ? "Dismiss" : "Close without an answer", corner: .leading, edge: edge) { model.closeNote(shown.id) }
                    .spotShown(isHovered)
                    .animation(SpotMotion.fade(isShown: isHovered), value: isHovered)
                    .allowsHitTesting(isHovered)
            }
        }
        .overlay(alignment: .bottom) {
            if stack.notes.count > 1 {
                NoteDots(model: model)
                    .offset(y: SpotTokens.noteDots + SpotTokens.noteDotsGap)
                    .transition(.opacity)
            }
        }
        .onHover { isHovered = $0 }
        .modifier(SpotPointerMove { model.point(at: .notes) })
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Notes")
    }
}

private struct NoteRing: ViewModifier {
    let model: SpotsModel
    let shape: SpotRoundShape

    func body(content: Content) -> some View {
        content.modifier(SpotSelectionRing(isSelected: model.isOnNotes && model.openSheetID == nil, shape: shape))
    }
}
