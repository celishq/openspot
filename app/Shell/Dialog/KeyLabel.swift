import OpenspotCore
import SwiftUI

struct KeyLabel: View {
    let title: String
    let key: String

    var body: some View {
        HStack(spacing: SpotTokens.timelineGap) {
            Text(title)
            Text(key)
                .opacity(SpotTheme.dialogKeyInk)
        }
    }
}
