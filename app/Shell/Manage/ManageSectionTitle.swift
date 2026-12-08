import OpenspotCore
import SwiftUI

struct ManageSectionTitle: View {
    let group: ManageGroup
    let isLit: Bool

    var body: some View {
        HStack(spacing: SpotTokens.manageRowPadding) {
            Text(group.title)
            Spacer(minLength: 0)
            if let count = group.count {
                Text("\(count)")
                    .monospacedDigit()
            }
        }
        .background {
            SpotRoundShape(radius: SpotTokens.manageRowRadius)
                .fill(isLit ? SpotTheme.settingsSelection : .clear)
                .padding(.vertical, -SpotTokens.manageListRowPadding)
                .padding(.horizontal, -SpotTokens.manageRowPadding)
        }
    }
}
