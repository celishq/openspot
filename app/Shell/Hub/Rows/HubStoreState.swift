import OpenspotCore
import SwiftUI

struct HubStoreState: View {
    let state: StoreState

    var body: some View {
        HStack(spacing: SpotTokens.hubRowPadding) {
            if state == .loading {
                SettingsWaitMark()
                    .frame(width: SpotTokens.hubListIcon)
                    .accessibilityLabel("Loading")
            } else if let line = state.line {
                Text(line)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: SpotTokens.hubListRow)
    }
}
