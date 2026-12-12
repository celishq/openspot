import OpenspotCore
import SwiftUI

struct LibraryStorePage: PageView {
    let model: SpotsModel
    let item: LibraryListItem
    @State private var scroll = PageScroll()

    var body: some View {
        let store = model.libraryStore
        let page = store?.page.flatMap { $0.id == item.id ? $0 : nil }
        PageForm(scroll: scroll, page: item.id, visit: 0, target: nil) {
            if let store, let page, !store.isFetchingPage {
                ForEach(item.parts, id: \.self) { part in
                    switch part {
                    case .stage, .title:
                        LibraryHero(model: model, item: item, part: part)
                    case .facts:
                        bare {
                            VStack(spacing: 0) {
                                Divider()
                                LibraryFactStrip(model: model, id: page.id, facts: page.storeFacts, showsRuns: true)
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
