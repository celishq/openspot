import OpenspotCore
import SwiftUI

struct LibrarySlots: View {
    let model: SpotsModel

    var body: some View {
        let shape = SpotRoundShape(SurfaceEdge(card: .small))
        ZStack(alignment: .topLeading) {
            ForEach(model.freeCells, id: \.self) { cell in
                let rect = SpotPlacement(index: 0, row: cell.row, column: cell.column, size: .small).rect
                Image(systemName: "plus")
                    .font(SpotType.librarySlotSymbol)
                    .foregroundStyle(.secondary)
                    .spotShown(model.pointedSlot == cell)
                    .frame(width: rect.width, height: rect.height)
                    .contentShape(shape)
                    .onTapGesture { model.offerSlot(cell) }
                    .accessibilityElement()
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("Add a Spot")
                    .help("Add a Spot")
                    .popover(isPresented: Binding(get: { model.slotOffer?.cell == cell }, set: { if !$0 { model.closeSlot() } }), arrowEdge: .trailing) {
                        LibrarySlotOffer(model: model)
                    }
                    .offset(x: rect.minX, y: rect.minY)
            }
        }
    }
}
