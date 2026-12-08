import OpenspotCore
import SwiftUI

struct ManageAbout: PageView {
    let model: SpotsModel
    let id: String

    var body: some View {
        let isOpen = model.manage.isAboutOpen
        disclosed("Information", isOpen: Binding(get: { isOpen }, set: { _ in model.toggleAbout() })) {
            if isOpen, model.arrangeStore?.page?.id != id {
                ProgressView()
                    .frame(maxWidth: .infinity)
            }
        }
        if isOpen, let store = model.arrangeStore, let page = store.page, page.id == id {
            StoreAbout(store: store, model: model, page: page)
                .id(page.id)
        }
    }
}
