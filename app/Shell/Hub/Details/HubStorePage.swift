import OpenspotCore
import SwiftUI

struct HubStorePage: PageView {
    let model: SpotsModel
    let item: HubListItem
    @State private var scroll = PageScroll()

    var body: some View {
        let store = model.hubStore
        let page = store?.page.flatMap { $0.id == item.id ? $0 : nil }
        PageForm(scroll: scroll, page: item.id, visit: 0, target: nil) {
            if let store, let page, !store.isFetchingPage {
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
                            .padding(.bottom, SpotTokens.settingsHeadingGap)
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
        .overlay {
            if store?.isFetchingPage == true, page != nil {
                ProgressView()
            }
        }
    }
}
