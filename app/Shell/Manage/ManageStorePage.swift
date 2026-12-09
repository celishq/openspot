import OpenspotCore
import SwiftUI

struct ManageStorePage: PageView {
    let model: SpotsModel
    let item: ManageItem
    @State private var scroll = PageScroll()

    var body: some View {
        let store = model.arrangeStore
        let page = store?.page.flatMap { $0.id == item.id ? $0 : nil }
        PageForm(scroll: scroll, page: item.id, visit: 0, target: nil) {
            if let store, let page {
                ForEach(item.parts, id: \.self) { part in
                    switch part {
                    case .stage, .title:
                        ManageHero(model: model, item: item, part: part)
                    case .facts:
                        bare { StoreFactsStrip(model: model, page: page) }
                    case .about:
                        StoreAbout(store: store, page: page)
                            .id(page.id)
                    case .banner, .settings, .openIt, .hidden, .permissions:
                        EmptyView()
                    }
                }
            } else {
                bare {
                    ProgressView()
                        .controlSize(.small)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, SpotTokens.manageMargin)
                }
            }
        }
    }
}
