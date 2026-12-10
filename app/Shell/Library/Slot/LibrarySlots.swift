import OpenspotCore
import SwiftUI

struct LibrarySlots: View {
    let model: SpotsModel

    var body: some View {
        let shape = SpotRoundShape(SurfaceEdge(card: .small))
        ZStack(alignment: .topLeading) {
            ForEach(model.freeCells, id: \.self) { cell in
                let rect = cell.rect
                SlotMark(isPointed: model.library.session.pointedSlot == cell)
                    .frame(width: rect.width, height: rect.height)
                    .contentShape(shape)
                    .onTapGesture { model.offerSlot(cell) }
                    .accessibilityElement()
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("Add a Spot")
                    .help("Add a Spot")
                    .popover(isPresented: Binding(get: { model.library.session.slotOffer?.cell == cell }, set: { if !$0 { model.closeSlot() } }), arrowEdge: .trailing) {
                        LibrarySlotOffer(model: model)
                    }
                    .offset(x: rect.minX, y: rect.minY)
            }
        }
    }
}

private struct SlotMark: View, Equatable {
    let isPointed: Bool

    var body: some View {
        let shape = SpotRoundShape(SurfaceEdge(card: .small))
        let line = shape.inset(by: SpotTokens.librarySlotInset)
        ZStack {
            SpotTheme.accent.opacity(SpotTheme.slotPointFill)
                .clipShape(shape)
                .spotShown(isPointed)
            SpotTheme.slotDash.dashedRing(of: line, width: SpotTokens.librarySlotRing, dash: SpotTokens.librarySlotDash)
                .spotShown(!isPointed)
            SpotTheme.accent.ring(of: line, width: SpotTokens.librarySlotRing)
                .spotShown(isPointed)
            Image(systemName: "plus")
                .font(SpotType.librarySlotSymbol)
                .foregroundStyle(SpotTheme.accent)
                .spotShown(isPointed)
        }
    }
}
