import OpenspotCore
import SwiftUI

struct ManageIconButton: View {
    let title: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.iconOnly)
                .font(SpotType.manageSwitchIcon)
                .symbolVariant(.none)
                .foregroundStyle(.primary)
                .frame(width: SpotTokens.manageSwitchWidth, height: SpotTokens.manageFilterIcon)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
    }
}
