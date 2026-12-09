import OpenspotCore
import SwiftUI

struct LibraryRowMark: View {
    let mark: LibraryMark

    var body: some View {
        switch mark {
        case .get:
            Text("Get")
                .font(SpotType.settingsCap)
                .padding(.horizontal, SpotTokens.libraryRowPadding)
                .padding(.vertical, SpotTokens.libraryRowGap)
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
                .frame(width: SpotTokens.libraryDot, height: SpotTokens.libraryDot)
                .help("Running")
                .accessibilityLabel("Running")
        }
    }
}
