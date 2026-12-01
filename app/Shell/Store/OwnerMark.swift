import OpenspotCore
import SwiftUI

struct OwnerMark: View {
    var body: some View {
        Text("Owner")
            .font(SpotType.small)
            .foregroundStyle(.secondary)
            .padding(.horizontal, SpotTokens.storeMarkPadding)
            .padding(.vertical, SpotTokens.storeMarkGap)
            .background(SpotTheme.ink.opacity(SpotTheme.hover), in: Capsule())
    }
}
