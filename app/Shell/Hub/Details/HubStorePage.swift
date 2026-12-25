import OpenspotCore
import SwiftUI

struct HubStorePage: PageView {
    let model: SpotsModel
    let item: HubListItem

    var body: some View {
        if let store = model.hubStore, let page = store.page, page.id == item.id, !store.isFetchingPage {
            HubItemStage(model: model, item: item)
            HubItemTitle(model: model, item: item)
            facts(of: page)
            StoreAbout(store: store, page: page)
                .id(page.id)
            HubStoreStanding(model: model, item: item)
        }
    }

    @ViewBuilder
    private func facts(of page: SpotPage) -> some View {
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
    }
}
