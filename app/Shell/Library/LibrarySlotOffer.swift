import OpenspotCore
import SwiftUI

struct LibrarySlotOffer: View {
    let model: SpotsModel
    @FocusState private var isSearching: Bool

    var body: some View {
        let offer = model.slotOffer
        let row = model.panel.row
        VStack(alignment: .leading, spacing: SpotTokens.manageRowGap) {
            if let note = offer?.note {
                Text(note)
                    .font(SpotType.settingsPageLine)
                Button("Open the Store") { model.showStoreFromSlot() }
                    .buttonStyle(.link)
            } else {
                TextField("Search", text: Binding(get: { offer?.query ?? "" }, set: { model.searchSlot($0) }))
                    .textFieldStyle(.roundedBorder)
                    .focused($isSearching)
                    .onSubmit { model.pickSlot() }
                    .onAppear { isSearching = true }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: SpotTokens.rowGap) {
                        ForEach(offer?.choices ?? []) { item in
                            if let entry = model.entry(item.id) {
                                SpotCardView(entry: entry, size: row, index: SpotPlaceDemoLayer.unselectable, isPressed: false, takesDrag: false, isDropTarget: false, model: model, onTap: { model.pickSlot(item.id) })
                            }
                        }
                    }
                }
                .frame(maxHeight: SpotTokens.librarySlotOfferHeight)
            }
        }
        .padding(SpotTokens.manageRowPadding)
        .frame(width: SpotTokens.width(columns: row.columns) + 2 * SpotTokens.manageRowPadding, alignment: .leading)
    }
}
