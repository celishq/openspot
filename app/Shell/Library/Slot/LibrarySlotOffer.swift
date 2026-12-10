import OpenspotCore
import SwiftUI

struct LibrarySlotOffer: View {
    let model: SpotsModel
    @FocusState private var isSearching: Bool

    var body: some View {
        let offer = model.library.session.slotOffer
        VStack(alignment: .leading, spacing: SpotTokens.libraryRowGap) {
            if let note = offer?.note {
                Text(note)
                    .font(SpotType.settingsPageLine)
                Button("Open the Store") { model.showStoreFromSlot() }
                    .buttonStyle(.link)
            } else {
                TextField("Search", text: Binding(get: { offer?.query ?? "" }, set: { model.searchSlot($0) }))
                    .textFieldStyle(.roundedBorder)
                    .focused($isSearching)
                    .defaultFocus($isSearching, true)
                    .onSubmit { model.pickSlot() }
                    .onKeyPress(.downArrow) { model.stepSlot(by: 1); return .handled }
                    .onKeyPress(.upArrow) { model.stepSlot(by: -1); return .handled }
                    .onKeyPress(.escape) { model.closeSlot(); return .handled }
                    .onAppear { isSearching = true }
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: SpotTokens.libraryRowGap) {
                            ForEach(offer?.choices ?? []) { item in
                                Button { model.pickSlot(item.id) } label: {
                                    Label {
                                        Text(item.title)
                                            .lineLimit(1)
                                    } icon: {
                                        LibraryItemIcon(model: model, item: item, side: SpotTokens.libraryListIcon)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(SpotTokens.libraryRowGap)
                                    .background(SpotTheme.ink.opacity(item.id == offer?.highlighted ? SpotTheme.selectedFill : 0), in: SpotRoundShape(radius: SpotTokens.libraryRowRadius))
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .id(item.id)
                            }
                        }
                    }
                    .frame(maxHeight: SpotTokens.librarySlotOfferHeight)
                    .onChange(of: offer?.highlighted) { _, id in
                        if let id { proxy.scrollTo(id) }
                    }
                }
            }
        }
        .padding(SpotTokens.libraryRowPadding)
        .frame(width: SpotTokens.librarySlotOfferWidth, alignment: .leading)
    }
}
