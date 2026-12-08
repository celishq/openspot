import OpenspotCore
import SwiftUI

struct ManageStorePage: View {
    let model: SpotsModel
    let item: ManageItem
    @State private var scroll = PageScroll()

    var body: some View {
        PageForm(scroll: scroll, page: item.id, visit: 0, target: nil) {
            ManageHero(model: model, item: item)
            if let store = model.arrangeStore, let page = store.page, page.id == item.id {
                StoreAbout(store: store, model: model, page: page)
                    .id(page.id)
            } else {
                Section {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}
