import OpenspotCore
import SwiftUI

struct HubSlots: View {
    let model: SpotsModel

    var body: some View {
        let shape = SpotRoundShape(SurfaceEdge(card: .small))
        ZStack(alignment: .topLeading) {
            ForEach(model.openRows.freeCells, id: \.self) { cell in
                let rect = cell.rect
                SlotMark(isPointed: model.hub.session.pointedSlot == cell)
                    .frame(width: rect.width, height: rect.height)
                    .contentShape(shape)
                    .onTapGesture { model.offerSlot(cell) }
                    .accessibilityElement()
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("Add a Spot")
                    .help("Add a Spot")
                    .popover(isPresented: Binding(get: { model.hub.session.slotOffer?.cell == cell }, set: { if !$0 { model.closeSlot() } }), arrowEdge: .trailing) {
                        HubSlotOffer(model: model)
                    }
                    .offset(x: rect.minX, y: rect.minY)
            }
        }
        .animation(SpotMotion.fade(isShown: model.showsSlots)) { $0.spotShown(model.showsSlots) }
    }
}

private struct SlotMark: View, Equatable {
    let isPointed: Bool

    var body: some View {
        let shape = SpotRoundShape(SurfaceEdge(card: .small))
        let line = shape.inset(by: SpotTokens.hubSlotInset)
        ZStack {
            SpotTheme.accent.opacity(SpotTheme.slotPointFill)
                .clipShape(shape)
                .spotShown(isPointed)
            SpotTheme.slotDash.dashedRing(of: line, width: SpotTokens.hubSlotRing, dash: SpotTokens.hubSlotDash)
                .spotShown(!isPointed)
            SpotTheme.accent.ring(of: line, width: SpotTokens.hubSlotRing)
                .spotShown(isPointed)
            Image(systemName: "plus")
                .font(SpotType.hubSlotSymbol)
                .foregroundStyle(SpotTheme.accent)
                .spotShown(isPointed)
        }
    }
}
