import OpenspotCore
import SwiftUI

struct HubRowMark: View {
    let mark: HubMark

    var body: some View {
        switch mark {
        case .get:
            Text(mark.title)
                .font(SpotType.pageCap)
                .padding(.horizontal, SpotTokens.hubRowPadding)
                .padding(.vertical, SpotTokens.hubRowGap)
                .background(SpotTheme.ink.opacity(SpotTheme.fill), in: Capsule())
        case .installed, .off:
            Text(mark.title)
                .font(SpotType.pageCap)
                .foregroundStyle(.secondary)
        case .needsYou:
            Text("!")
                .font(SpotType.pageBadge)
                .foregroundStyle(SpotTheme.settingsBadgeInk)
                .frame(width: SpotTokens.pageBadge, height: SpotTokens.pageBadge)
                .background(SpotTheme.settingsBadge, in: Circle())
                .help(mark.title)
                .accessibilityLabel(mark.title)
        case .update, .changed:
            Image(systemName: mark.symbol.map { "\($0).circle" } ?? "")
                .foregroundStyle(.secondary)
                .help(mark.title)
                .accessibilityLabel(mark.title)
        case .running:
            Circle()
                .fill(SpotTheme.settingsDone)
                .frame(width: SpotTokens.hubDot, height: SpotTokens.hubDot)
                .help(mark.title)
                .accessibilityLabel(mark.title)
        }
    }
}
