import OpenspotCore
import SwiftUI

struct StoreFactsStrip: View {
    let page: StorePage

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            ManageFactStrip(facts: page.storeFacts, showsRuns: true)
            Divider()
        }
        .padding(.horizontal, -SpotTokens.pageTileBleed)
        .padding(.bottom, SpotTokens.settingsHeadingGap)
    }
}
