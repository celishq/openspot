import OpenspotCore
import SwiftUI

struct TimelineCount: View {
    let count: Int

    var body: some View {
        Text("\(count)")
            .font(SpotType.detail.weight(.bold))
            .monospacedDigit()
            .foregroundStyle(SpotTheme.timelineBadgeInk)
            .frame(minWidth: SpotTokens.timelineBadge, minHeight: SpotTokens.timelineBadge)
            .padding(.horizontal, SpotTokens.timelineBadgeSide)
            .background(SpotTheme.timelineBadge, in: Capsule())
            .overlay { Capsule().strokeBorder(SpotTheme.timelinePage, lineWidth: SpotTokens.timelineBadgeRing) }
            .alignmentGuide(.top) { $0.height / 2 }
            .alignmentGuide(.trailing) { $0.width / 2 }
    }
}
