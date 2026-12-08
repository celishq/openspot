import OpenspotCore
import SwiftUI

struct ManageIconButton: View {
    let title: String
    let symbol: String
    let isOn: Bool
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
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
