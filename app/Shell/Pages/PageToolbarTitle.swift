import OpenspotCore
import SwiftUI

struct PageToolbarTitle: View {
    let scroll: PageScroll
    let title: String
    let isFixed: Bool

    var body: some View {
        Text(title)
            .font(SpotType.settingsPageTitle)
            .lineLimit(1)
            .padding(.leading, SpotTokens.pageToolbarTitleGap)
            .spotShown(isFixed || scroll.isTitleShown)
            .allowsHitTesting(isFixed || scroll.isTitleShown)
    }
}
