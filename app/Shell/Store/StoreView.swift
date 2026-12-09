import OpenspotCore
import SwiftUI

struct StoreView: PageView {
    let store: Store
    let model: SpotsModel?

    var body: some View {
        if let page = store.page {
            Form {
                bare {
                    StorePreview(store: store, model: model, page: page)
                        .padding(.horizontal, -SpotTokens.pageTileBleed)
                        .padding(.bottom, SpotTokens.settingsHeadingGap)
                }
                bare { StoreFactsStrip(model: model, page: page) }
                StoreAbout(store: store, page: page)
                    .id(page.id)
            }
            .formStyle(.grouped)
            .contentMargins(.horizontal, SpotTokens.pageMargin - SpotTokens.pageFormInset, for: .scrollContent)
        }
    }
}
