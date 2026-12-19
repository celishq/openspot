import OpenspotCore
import SwiftUI

struct DialogButtonStyle: ButtonStyle {
    var isMain = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = SpotRoundShape(SurfaceEdge(radius: SpotTokens.dialogCorner).inner(by: SpotTokens.dialogInset))
        configuration.label
            .font(SpotType.strong)
            .lineLimit(1)
            .foregroundStyle(ink(configuration.role))
            .padding(.horizontal, SpotTokens.dialogGap)
            .frame(maxWidth: .infinity, minHeight: SpotTokens.dialogButtonHeight)
            .background(fill, in: shape)
            .contentShape(shape)
            .opacity(configuration.isPressed ? SpotTheme.dialogPressed : isEnabled ? 1 : SpotTheme.dialogDisabled)
    }

    private var fill: Color {
        isMain ? SpotTheme.accent.color : Color.primary.opacity(SpotTheme.settingsQuietFill)
    }

    private func ink(_ role: ButtonRole?) -> Color {
        if isMain { return SpotTheme.dialogMainInk }
        return role == .destructive ? SpotTheme.dialogDestructive : .primary
    }
}

extension ButtonStyle where Self == DialogButtonStyle {
    static var dialogMain: DialogButtonStyle { DialogButtonStyle(isMain: true) }
}
