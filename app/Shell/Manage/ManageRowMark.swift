import OpenspotCore
import SwiftUI

struct ManageRowMark: View {
    let mark: ManageMark

    var body: some View {
        switch mark {
        case .get:
            Text("Get")
                .font(SpotType.settingsCap)
                .padding(.horizontal, SpotTokens.manageRowPadding)
                .padding(.vertical, SpotTokens.manageRowGap)
                .background(SpotTheme.ink.opacity(SpotTheme.fill), in: Capsule())
                .accessibilityLabel("Get")
        case .installed:
            Text("Installed")
                .font(SpotType.settingsCap)
                .foregroundStyle(.secondary)
        case .needsYou:
            Text("!")
                .font(SpotType.settingsBadge)
                .foregroundStyle(SpotTheme.settingsBadgeInk)
                .frame(width: SpotTokens.settingsBadge, height: SpotTokens.settingsBadge)
                .background(SpotTheme.settingsBadge, in: Circle())
                .help("Needs You")
                .accessibilityLabel("Needs You")
        case .update:
            Image(systemName: "arrow.down.circle")
                .foregroundStyle(.secondary)
                .help("Update")
                .accessibilityLabel("Update")
        case .running:
            Circle()
                .fill(SpotTheme.settingsDone)
                .frame(width: SpotTokens.manageDot, height: SpotTokens.manageDot)
                .help("Running")
                .accessibilityLabel("Running")
        }
    }
}
