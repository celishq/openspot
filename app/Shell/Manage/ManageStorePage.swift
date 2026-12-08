import OpenspotCore
import SwiftUI

struct ManageStorePage: PageView {
    let model: SpotsModel
    let item: ManageItem
    @State private var scroll = PageScroll()
    @State private var allSigners: String?

    var body: some View {
        PageForm(scroll: scroll, page: item.id, visit: 0, target: nil) {
            ManageHero(model: model, item: item)
            if let store = model.arrangeStore, let page = store.page, page.id == item.id {
                StoreAbout(store: store, model: model, page: page)
                    .id(page.id)
            } else {
                group("Information") {
                    informationRows(item.facts, signedLine: item.signedLine, page: nil, allSigners: $allSigners)
                }
            }
        }
    }
}
