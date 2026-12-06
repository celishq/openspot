import OpenspotCore
import SwiftUI

struct PageToolbarTitle: View {
    let title: String

    var body: some View {
        Text(title)
            .font(SpotType.settingsPageTitle)
            .lineLimit(1)
            .padding(.leading, SpotTokens.pageToolbarTitleGap)
    }
}
