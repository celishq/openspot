import OpenspotCore
import SwiftUI

struct StoreFactsStrip: View {
    let model: SpotsModel?
    let page: StorePage

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            LibraryFactStrip(model: model, id: page.id, facts: page.storeFacts, showsRuns: true)
            Divider()
        }
        .padding(.horizontal, -SpotTokens.pageTileBleed)
        .padding(.bottom, SpotTokens.settingsHeadingGap)
    }
}
