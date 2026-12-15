import OpenspotCore
import SwiftUI

struct HubHidePill: View {
    let isOver: Bool

    var body: some View {
        Label("Hide", systemImage: "eye.slash")
            .font(SpotType.pageToolbarTitle)
            .foregroundStyle(isOver ? SpotTheme.onAccent.color : .primary)
            .padding(.horizontal, SpotTokens.hubHidePillInset)
            .frame(height: SpotTokens.hubHidePill)
            .spotGlass(isOver ? .regular.tint(SpotTheme.settingsSelection) : .regular, in: Capsule())
            .scaleEffect(isOver ? MotionTokens.targetScale : 1)
            .animation(SpotMotion.press, value: isOver)
    }
}
