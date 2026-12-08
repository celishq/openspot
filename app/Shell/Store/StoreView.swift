import OpenspotCore
import SwiftUI

struct StoreView: PageView {
    let store: Store
    let model: SpotsModel?
    @State var areFilesFolded = true
    @State var allSigners: String?

    var body: some View {
        if let page = store.page {
            Form {
                spotPage(page)
            }
            .formStyle(.grouped)
            .contentMargins(.horizontal, SpotTokens.pageMargin - SpotTokens.pageFormInset, for: .scrollContent)
            .onChange(of: store.page?.id) {
                areFilesFolded = true
            }
        }
    }
}
