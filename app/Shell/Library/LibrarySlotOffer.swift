import OpenspotCore
import SwiftUI

struct LibrarySlotOffer: View {
    let model: SpotsModel
    @FocusState private var isSearching: Bool

    var body: some View {
        let offer = model.slotOffer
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
                    LazyVStack(alignment: .leading, spacing: SpotTokens.manageRowGap) {
                        ForEach(offer?.choices ?? []) { item in
                            Button { model.pickSlot(item.id) } label: {
                                Label {
                                    Text(item.title)
                                        .lineLimit(1)
                                } icon: {
                                    ManageItemIcon(model: model, item: item, side: SpotTokens.manageListIcon)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .padding(.vertical, SpotTokens.manageRowGap)
                        }
                    }
                }
                .frame(maxHeight: SpotTokens.librarySlotOfferHeight)
            }
        }
        .padding(SpotTokens.manageRowPadding)
        .frame(width: SpotTokens.librarySlotOfferWidth, alignment: .leading)
    }
}
