import OpenspotCore
import SwiftUI

struct HubStorePage: PageView {
    let model: SpotsModel
    let item: HubListItem

    var body: some View {
        if let store = model.hubStore, let page = store.page, page.id == item.id, !store.isFetchingPage {
            ForEach(HubPart.ofStore, id: \.self) { part in
                switch part {
                case .stage, .title:
                    HubHero(model: model, item: item, part: part)
                case .facts:
                    if page.history.isSigned {
                        SignedHistorySection(history: page.history)
                            .id(["signed", page.id])
                    }
                    bare {
                        VStack(spacing: 0) {
                            Divider()
                            FactStrip(page: page)
                            Divider()
                        }
                        .padding(.horizontal, -SpotTokens.pageTileBleed)
                    }
                case .about:
                    StoreAbout(store: store, page: page)
                        .id(page.id)
                    HubStoreStanding(model: model, item: item)
                case .banner, .settings, .openIt, .hidden, .permissions:
                    EmptyView()
                }
            }
        }
    }
}
