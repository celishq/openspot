import OpenspotCore
import SwiftUI

struct SettingsTabButton: View {
    let tab: SettingsTab
    let isChosen: Bool
    let count: Int
    let action: () -> Void

    var body: some View {
        VStack(spacing: SpotTokens.settingsLineGap) {
            Image(systemName: symbol)
                .font(SpotType.settingsTabSymbol)
                .frame(height: SpotTokens.settingsTabSymbol)
                .overlay(alignment: .topTrailing) {
                    if count > 0 {
                        Text("\(count)")
                            .font(SpotType.settingsBadge)
                            .foregroundStyle(SpotTheme.settingsBadgeInk)
                            .frame(minWidth: SpotTokens.settingsBadge, minHeight: SpotTokens.settingsBadge)
                            .background(SpotTheme.settingsBadge, in: Circle())
                            .offset(SpotTokens.settingsTabBadgeOffset)
                    }
                }
            Text(tab.title)
                .font(SpotType.settingsLine)
                .lineLimit(1)
        }
        .foregroundStyle(isChosen ? AnyShapeStyle(SpotTheme.settingsSelection) : AnyShapeStyle(.secondary))
        .padding(.horizontal, SpotTokens.settingsTabPadding)
        .frame(height: SpotTokens.settingsTabBar - 2 * SpotTokens.settingsTabPadding)
        .background(SpotTheme.ink.opacity(isChosen ? SpotTheme.hover : 0), in: SpotRoundShape(radius: SpotTokens.pageTileRadius))
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(tab.title)
    }

    private var symbol: String {
        switch tab {
        case .account: "person.crop.circle"
        case .section(let section): section.symbol
        case .spots: "square.grid.2x2"
        }
    }
}
