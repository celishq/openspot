import OpenspotCore
import SwiftUI

struct HubStorePage: PageView {
    let model: SpotsModel
    let item: HubListItem

    var body: some View {
        if let store = model.hubStore, let page = store.page, page.id == item.id, !store.isFetchingPage {
            ForEach(item.parts, id: \.self) { part in
                switch part {
                case .stage, .title:
                    HubHero(model: model, item: item, part: part)
                case .facts:
                    bare {
                        VStack(spacing: 0) {
                            Divider()
                            HubFactStrip(model: model, id: page.id, facts: page.storeFacts, showsRuns: true)
                            Divider()
                        }
                        .padding(.horizontal, -SpotTokens.pageTileBleed)
                    }
                case .about:
                    StoreAbout(store: store, page: page)
                        .id(page.id)
                case .banner, .settings, .openIt, .hidden, .permissions:
                    EmptyView()
                }
            }
        }
    }
}
