import OpenspotCore
import SwiftUI

struct HubRowMark: View {
    let mark: HubMark

    var body: some View {
        switch mark {
        case .get:
            Text("Get")
                .font(SpotType.settingsCap)
                .padding(.horizontal, SpotTokens.hubRowPadding)
                .padding(.vertical, SpotTokens.hubRowGap)
                .background(SpotTheme.ink.opacity(SpotTheme.fill), in: Capsule())
                .accessibilityLabel("Get")
        case .installed:
            Text("Installed")
                .font(SpotType.settingsCap)
                .foregroundStyle(.secondary)
        case .needsYou(let need):
            Text("!")
                .font(SpotType.settingsBadge)
                .foregroundStyle(SpotTheme.settingsBadgeInk)
                .frame(width: SpotTokens.settingsBadge, height: SpotTokens.settingsBadge)
                .background(SpotTheme.settingsBadge, in: Circle())
                .help(need.title)
                .accessibilityLabel(need.title)
        case .update:
            Image(systemName: "arrow.down.circle")
                .foregroundStyle(.secondary)
                .help("Update")
                .accessibilityLabel("Update")
        case .changed:
            Image(systemName: "arrow.up.circle")
                .foregroundStyle(.secondary)
                .help("Changed since published")
                .accessibilityLabel("Changed since published")
        case .running:
            Circle()
                .fill(SpotTheme.settingsDone)
                .frame(width: SpotTokens.hubDot, height: SpotTokens.hubDot)
                .help("Running")
                .accessibilityLabel("Running")
        }
    }
}
