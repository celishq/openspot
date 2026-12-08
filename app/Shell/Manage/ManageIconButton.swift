import OpenspotCore
import SwiftUI

struct ManageIconButton: View {
    let title: String
    let symbol: String
    let isOn: Bool
    var count = 0
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(SpotType.manageSwitchIcon)
                .symbolVariant(.none)
                .foregroundStyle(isOn ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                .frame(width: SpotTokens.manageSwitchWidth, height: SpotTokens.manageFilterIcon)
                .background(isOn ? SpotTheme.ink.opacity(SpotTheme.fill) : .clear, in: Capsule())
                .overlay(alignment: .topTrailing) {
                    if count > 0 { badge }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var badge: some View {
        Text("\(count)")
            .font(SpotType.manageFilterBadge)
            .foregroundStyle(SpotTheme.settingsBadgeInk)
            .padding(.horizontal, SpotTokens.manageRowGap)
            .frame(minWidth: SpotTokens.manageFilterBadge, minHeight: SpotTokens.manageFilterBadge)
            .background(SpotTheme.settingsBadge, in: Capsule())
    }
}
