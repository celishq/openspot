import OpenspotCore
import SwiftUI

struct StoreView: View {
    let store: Store
    let model: SpotsModel?

    var body: some View {
        if let page = store.page {
            Form {
                StoreAbout(store: store, model: model, page: page)
                    .id(page.id)
            }
            .formStyle(.grouped)
            .contentMargins(.horizontal, SpotTokens.pageMargin - SpotTokens.pageFormInset, for: .scrollContent)
        }
    }
}
